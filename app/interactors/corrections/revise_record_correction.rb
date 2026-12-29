# Changes a pending correction in place. New values go through the same
# validation as a submission (Corrections::ValidateRecordCorrection).
class Corrections::ReviseRecordCorrection
  include Interactor

  def call
    correction = context.record_correction
    context.fail!(messages: 'Nothing to change') if context.correction.nil? && context.attributes.blank?

    correction.assign_attributes(context.attributes)
    assign_values!(correction) unless context.correction.nil?
    context.fail!(messages: correction.errors.messages) unless correction.save
  rescue ArgumentError => e # an unknown source_type
    context.fail!(messages: e.message)
  end

  private

  def assign_values!(correction)
    validation = Corrections::ValidateRecordCorrection.call(
      record: correction.record, user: context.user, correction: context.correction
    )
    context.fail!(messages: validation.messages) unless validation.success?

    correction.assign_attributes(correction_json: validation.correction.to_json, change_notes: validation.change_notes)
  end
end
