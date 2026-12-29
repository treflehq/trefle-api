class Api::V1::RecordCorrectionsController < Api::ApiController
  before_action :set_record, only: %i[create]
  before_action :set_record_correction, only: %i[update accept reject]
  before_action :require_editor!, only: %i[update]
  before_action :require_reviewer!, only: %i[accept reject]

  # What the values accepted here are recorded under (config/traits.yml):
  # 'community' is kept for what a person reviewed in the admin.
  ACCEPTED_SOURCE = 'data'.freeze

  FILTERABLE_FIELDS = %w[
    id
    user_id
    record_id
    record_type
    warning_type
    change_status
    change_type
    accepted_by
    source_type
    source_reference
  ].freeze

  ORDERABLE_FIELDS = %w[
    id
    created_at
    updated_at
    decided_at
    user_id
    record_id
    record_type
    warning_type
    change_status
    change_type
    accepted_by
    source_type
    source_reference
  ].freeze

  def index
    # Paginated once, by #collection: a second pagy counted the page it was
    # given, so `total` was the page size and page 2 answered 400.
    @collection = collection

    links = collection_links(@collection, name: :record_corrections)

    render_serialized_collection(
      @collection,
      RecordCorrectionSerializer,
      links: links
    )
  end

  def show
    @resource = RecordCorrection.find(params[:id])

    render_serialized_resource(
      @resource,
      RecordCorrectionSerializer,
      meta: resource_metadata(@resource)
    )
  end

  # Create a correction
  def create
    submission = SubmitCorrection.call(
      record: @record,
      user: current_user,
      correction: params[:correction]&.to_unsafe_hash,
      notes: params[:notes],
      change_type: params[:change_type],
      source_type: params[:source_type],
      source_reference: params[:source_reference]
    )

    if submission.success?
      render_serialized_resource(
        submission.record_correction,
        RecordCorrectionSerializer,
        meta: resource_metadata(submission.record_correction),
        status: submission.record_correction.id_previously_changed? ? :created : :no_content
      )
    else
      render_error(submission.messages, :unprocessable_entity)
    end
  end

  # Change a pending correction: its author or an admin. Only the keys sent
  # change; `correction` is replaced as a whole.
  def update
    @record_correction.with_lock do
      next render_already_decided unless @record_correction.pending_change_status?

      revision = Corrections::ReviseRecordCorrection.call(
        record_correction: @record_correction,
        user: current_user,
        correction: params[:correction]&.to_unsafe_hash,
        attributes: params.permit(:notes, :source_type, :source_reference).to_h
      )
      next render_error(revision.messages, :unprocessable_entity) unless revision.success?

      render_record_correction
    end
  end

  def accept
    decide do |correction|
      reason = not_acceptable_reason(correction)
      next render_error(reason, :unprocessable_entity) if reason

      correction.accept!(current_user.id, source: ACCEPTED_SOURCE)
      # accept! leaves a refused correction pending, with the reason as the
      # last line of its notes.
      next if correction.reload.accepted_change_status?

      render_error(correction.notes.to_s.lines.last.to_s.strip, :unprocessable_entity)
    end
  end

  def reject
    decide(&:reject!)
  end

  protected

  # Runs the decision given as a block, then records the comment and renders
  # the correction, unless the block rendered why it could not. The lock keeps
  # two reviewers from deciding the same correction at once.
  def decide
    comment = params[:comment].to_s.strip.presence
    max = RecordCorrection::MAX_REVIEW_COMMENT_LENGTH
    return render_error("comment is too long (#{max} characters at most)", :unprocessable_entity) if comment && comment.length > max

    @record_correction.with_lock do
      next render_already_decided unless @record_correction.pending_change_status?

      yield @record_correction
      next if performed?

      @record_correction.update!(review_comment: comment) if comment
      render_record_correction
    end
  end

  # Accepting a deletion or a Checks:: warning destroys or merges species
  # records, which cannot be undone: those stay in the admin.
  def not_acceptable_reason(correction)
    return 'A deletion can only be accepted in the admin' if correction.deletion_change_type?
    return "A #{correction.warning_type} warning can only be accepted in the admin" if correction.warning_type&.start_with?('Checks::')

    "Corrections on #{correction.record_type} are not supported yet" unless correction.record.is_a?(::Species)
  end

  def render_already_decided
    render_error("This correction is already #{@record_correction.change_status}", :conflict)
  end

  def render_record_correction
    render json: Panko::Response.new({
      data: RecordCorrectionSerializer.new.serialize(@record_correction),
      meta: resource_metadata(@record_correction).merge(dataset_version_meta)
    })
  end

  def set_record_correction
    @record_correction = RecordCorrection.find(params[:id])
  end

  # A client-side JWT is handed to browsers, so it never edits nor decides,
  # whoever claimed it.
  def require_editor!
    return if @jwt.nil? && (current_user.admin? || @record_correction.user_id == current_user.id)

    render_error('Only the author of a correction or an admin can change it', :forbidden)
  end

  def require_reviewer!
    return if @jwt.nil? && current_user.admin?

    render_error('Only an admin can accept or reject a correction', :forbidden)
  end

  def set_record
    @record = set_record_species || set_record_poly
  end

  def set_record_species
    return unless params[:species_id]

    Species.friendly_or_synonym!(params[:species_id])
  end

  # Only these record types accept corrections; never constantize
  # user input (remote code execution / arbitrary model access).
  CORRECTABLE_TYPES = {
    'species' => ::Species,
    'plant' => ::Plant,
    'plants' => ::Plant
  }.freeze

  def set_record_poly
    return unless params[:record_type] && params[:record_id]

    record_class = CORRECTABLE_TYPES[params[:record_type].to_s.downcase]

    record_class&.friendly&.find(params[:record_id])
  end

  def collection
    return @collection if @collection

    @collection ||= RecordCorrection.all
    @collection = @collection.where(record: Species.friendly_or_synonym!(params[:species_id])) if params[:species_id]
    @collection = @collection.where(user_id: current_user.id) if params[:mine]

    # @collection = @collection.preload(:plant, :genus, :synonyms)

    @collection = apply_filters(@collection, FILTERABLE_FIELDS)
    @collection = apply_sort(@collection, ORDERABLE_FIELDS, default_sort: { updated_at: :desc, id: :desc })

    @pagy, @collection = pagy(@collection)
    @collection
  end

end
