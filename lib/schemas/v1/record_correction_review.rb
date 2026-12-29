module Schemas
  module V1
    # The bodies of PATCH /corrections/{id} and of its accept and reject actions.
    module RecordCorrectionReview
      # Same fields as a submission, all optional: only those sent change.
      def self.update_request_body
        body = RecordCorrection.request_body
        body.merge(properties: body[:properties].except(:source_type).merge(
          source_type: { type: :string, enum: ::RecordCorrection.source_types.keys, description: 'See the submission of a correction' }
        ))
      end

      def self.review_request_body
        Helpers.object_of({
          comment: { type: :string, nullable: true, maxLength: ::RecordCorrection::MAX_REVIEW_COMMENT_LENGTH,
                     description: 'Why the correction is accepted or rejected. Public, returned as `review_comment`' }
        })
      end
    end
  end
end
