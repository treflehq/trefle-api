# == Schema Information
#
# Table name: record_corrections
#
#  id               :bigint           not null, primary key
#  accepted_by      :integer
#  change_notes     :text
#  change_status    :integer          default("pending"), not null
#  change_type      :integer          default("addition"), not null
#  correction_json  :text
#  decided_at       :datetime
#  notes            :text
#  record_type      :string
#  review_comment   :text
#  source_reference :string
#  source_type      :integer          default("external"), not null
#  warning_type     :string
#  created_at       :datetime         not null
#  updated_at       :datetime         not null
#  record_id        :bigint
#  user_id          :bigint
#
# Indexes
#
#  index_record_corrections_on_record_type_and_record_id  (record_type,record_id)
#
# Foreign Keys
#
#  fk_rails_...  (user_id => users.id)
#
class RecordCorrection < ApplicationRecord
  belongs_to :record, polymorphic: true, optional: true
  belongs_to :user, optional: true

  scope :status, ->(s) { where(change_status: s) }
  # Filed by a person, through the site or the API: a correction carries no
  # warning_type, a report carries 'report'. The checks and audits always set
  # their class name there. The accounts automated agents file from
  # (User::AUTOMATED_ACCOUNT_TYPE) are not people either; an anonymous
  # correction is (hence the NULL, which a bare NOT IN would drop).
  scope :from_people, lambda {
    filed = where(warning_type: [nil, 'report'])
    filed.where(user_id: nil).or(filed.where.not(user_id: User.automated.select(:id)))
  }
  # Ex:- scope :active, -> {where(:active => true)}

  include Filterable
  include Sortable
  include Scopes::RecordCorrections

  enum :change_type, { addition: 0, update: 1, deletion: 2 }, suffix: true
  enum :change_status, { pending: 0, accepted: 1, rejected: 2 }, suffix: true
  enum :source_type, { external: 0, observation: 1, report: 2 }, suffix: true

  before_validation :set_change_type
  before_save :stamp_decision, if: :will_save_change_to_change_status?
  validates :source_reference,
            presence: { if: proc {|r| r.external_source_type? },
                        message: 'You need to provide a reference (a link, a publication...) if the correction dont comes from an observation' }

  def set_change_type
    self.change_type = (record ? :update : :addition) unless deletion_change_type?
  end

  # Every path that decides a correction (accept!, reject!, resolve!, the
  # checks, the data workers) goes through a status change; the date is taken
  # there rather than in each of them.
  def stamp_decision
    return if will_save_change_to_decided_at?

    self.decided_at = pending_change_status? ? nil : Time.current
  end

  MAX_REVIEW_COMMENT_LENGTH = 2_000

  def self.report!(record:, user:, change_type: :update, notes: nil)
    rc = RecordCorrection.where(
      record: record,
      user: user,
      source_type: :report,
      change_type: change_type
    ).first_or_create!
    rc.update!({
      notes: notes,
      warning_type: :report
    }.compact)
    rc
  end

  # source: what the values are recorded under. 'community' says a person
  # reviewed them (the admin); the API accepts under 'data'.
  def accept!(user_id = nil, source: 'community')
    return unless pending_change_status?
    return unless record_type == 'Species'
    return accept_check!(user_id) if warning_type&.starts_with?('Checks::')

    return accept_deletion!(user_id) if deletion_change_type?
    return unable_to_accept!('it carries no value to apply') if correction_json.blank?

    refused = refused_values(source)
    return unable_to_accept!(refused) if refused

    res = ::Ingester::Species.new(JSON.parse(correction_json), species_id: record_id, source: source).ingest!
    return unable_to_accept!(res[:errors].join(', ')) unless res[:valid]

    update(accepted_by: user_id, change_status: :accepted)
  rescue ::Ingester::IngesterException, ActiveRecord::RecordInvalid => e
    # A correction the ingester refuses (a rename to a genus we do not hold,
    # a synonym that cannot be written) stays pending, with the reason.
    unable_to_accept!(e.message)
  end

  def accept_deletion!(user_id = nil)
    record.destroy!
    update(accepted_by: user_id, change_status: :accepted)
  end

  # A source other than 'community' can lose the arbitration on some values,
  # which the ingester drops without an error. Such a correction would read
  # "accepted" with part of it never written, so it is refused as a whole.
  def refused_values(source)
    return if source == 'community'

    res = ::Ingester::Species.new(JSON.parse(correction_json), species_id: record_id, source: source, dry_run: true).ingest!
    res[:refused].map {|attr, reason| "#{attr}: #{reason}" }.join(', ').presence
  end

  def unable_to_accept!(reason)
    update(notes: [notes, "Unable to accept, #{reason}"].compact.join("\n"))
  end

  # If the correction if from a check, we delegate this to the check
  def accept_check!(user_id = nil)
    check = warning_type.constantize.new(record_id, correction: self)
    check.accept!(user_id)
  end

  # Accept without applying the changes
  def resolve!(user_id = nil)
    update(
      accepted_by: user_id,
      change_status: :accepted,
      notes: [notes, 'Other corrections resolved this correction'].compact.join("\n")
    )
  end

  def reject!
    update(
      change_status: :rejected
    )
  end

  def update_scientific_name_references(new_scientific_name = nil)
    new_scientific_name ||= record.scientific_name

    if change_notes
      notes = JSON.parse(change_notes)
      notes['scientific_name'] = new_scientific_name if notes['scientific_name']
      self.change_notes = notes.to_json
    end

    if correction_json
      correction = JSON.parse(correction_json)
      correction['scientific_name'] = new_scientific_name if correction['scientific_name']
      self.correction_json = correction.to_json
    end
    save
  end

end
