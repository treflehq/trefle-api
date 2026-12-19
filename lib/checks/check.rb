module Checks
  USER = User.find_by_email('andre@trefle.io')

  # What a check's #run returns when it could not reach a verdict (a source
  # out of reach, a name no reference knows). Unlike nil, it leaves an open
  # warning open.
  UNCHECKED = :unchecked

  class Check

    attr_reader :species, :existing_check

    # correction: the warning being decided, when there is one. A species can
    # hold several warnings of the same check (a rejected one, then the one
    # filed after it, or one per attribute), so looking it up again from the
    # species alone could pick the wrong one: accepting a pending warning
    # then silently did nothing, because the first one found was the old
    # rejected one.
    def initialize(species_id, correction: nil)
      @species = Species.friendly.find(species_id)
      @existing_check = correction || RecordCorrection.where(
        record: @species,
        warning_type: self.class.to_s
      ).order(:change_status, id: :desc).first # pending first, then the latest
    end

    # This is the generic acceptance
    def accept!(user_id = nil)
      return unless @existing_check.pending_change_status?
      return unless @existing_check.record_type == 'Species'

      if @existing_check.deletion_change_type?
        @existing_check.record.destroy!
        @existing_check.update(
          accepted_by: user_id,
          change_status: :accepted
        )
      else
        correction = JSON.parse(@existing_check.correction_json)
        i = ::Ingester::Species.new(correction, species_id: @existing_check.record_id, source: 'community')
        res = i.ingest!
        if res[:valid]
          @existing_check.update(
            accepted_by: user_id,
            change_status: :accepted
          )
        else
          @existing_check.unable_to_accept!(res[:errors].join(', '))
        end
      end
    rescue ::Ingester::IngesterException, ActiveRecord::RecordInvalid => e
      @existing_check.unable_to_accept!(e.message)
    end

    def self.run(species_id)
      c = new(species_id)
      puts "[Checking #{self.class.to_s.humanize}] for [#{species_id}] Running... (Existing check is #{c.existing_check.inspect})"
      result = c.run
      puts "[Checking #{self.class.to_s.humanize}] for [#{species_id}] Result -> #{result.inspect}..."

      c.close_and_resolve! if result.nil? && c.existing_check
      c
    end

    def close_and_resolve!
      @existing_check.resolve! if @existing_check&.pending_change_status?
    end

    protected

    def log(str)
      Rails.logger.warn "[Check #{self.class.to_s.humanize}][#{@species&.slug || 'unknown-species'}] #{str}"
    end

    def get_or_create_warning_for_record(params, correction = nil)
      return if @existing_check&.reload&.pending_change_status?

      if correction
        result = Ingester::Species.new(correction, dry_run: true, species_id: @species.id, source: 'community').ingest!

        pp result
        params[:change_notes] = result[:changes].to_json
        params[:correction_json] = correction.to_json
      end

      if @existing_check&.accepted_change_status?
        @existing_check.update! report_params(params)
      else
        RecordCorrection.create! report_params(params)
      end
    end

    def report_params(params)
      params[:notes] = @existing_check ? [@existing_check.notes, "Reopened on #{Time.zone.now}", params[:notes]].compact.join("\n") : params[:notes]

      {
        change_status: :pending,
        record: @species,
        source_type: :report,
        warning_type: self.class.to_s,
        user: USER
      }.merge(params)
    end

  end
end
