require 'swagger_helper'

describe 'Corrections API' do

  before :each do
    # expect(RecordCorrection.count).to eq(0)
    record = Species.where.not(maximum_height_cm: nil).first
    create(
      :record_correction,
      record: record,
      notes: 'The height is wrong, it\'s way smaller',
      correction_json: {
        scientific_name: record.scientific_name,
        maximum_height_value: record.maximum_height_cm / 2,
        maximum_height_unit: 'cm'
      }.to_json
    )
    create(
      :record_correction,
      notes: 'Is the author okay ?'
    )
    # create(
    #   :record_correction,
    #   change_type: :addition,
    #   correction_json: {
    #     scientific_name: "Abies maximus subsp. totalus",
    #     author: 'Aubin',
    #     year: '2020',
    #     observations: 'This tree doesn\'t exists'
    #   }.to_json,
    #   change_status: :rejected,
    #   notes: 'Here is a new species !',
    # )
  end

  after do |example|
    JsonApiHelper.save_example(example, response)
  end

  let(:user) { create(:user) }

  path '/corrections' do

    get 'Searches corrections' do
      tags 'Corrections'
      consumes 'application/json'
      produces 'application/json'
      description 'List corrections'
      operationId 'listCorrections'
      security [{ token: [] }, { bearerAuth: [] }]
      parameters :filter_corrections, :order_corrections, :page, :per_page

      response '200', 'Success' do
        schema JsonApiHelper.array_schema(
          'correction',
          links: Schemas::Helpers.pagination_links,
          meta: Schemas::Helpers.pagination_meta
        )
        let(:token) { user.token }
        run_test!
      end

      response '401', 'Invalid credentials' do
        schema Schemas::Helpers.error_schema
        let(:token) { 'invalid' }
        run_test!
      end

      response '400', 'Unknown filter, filter_not, order or range key, or invalid filter value' do
        schema Schemas::Helpers.error_schema
        let(:token) { user.token }
        let(:filter) { { not_a_field: 'x' } }
        run_test!
      end

      response_too_many_requests
    end
  end

  path '/corrections/{id}' do

    get 'Retrieve a correction' do
      tags 'Corrections'
      consumes 'application/json'
      produces 'application/json'
      description 'Get a correction'
      operationId 'getCorrection'
      parameter name: :id, required: true, in: :path, type: :string, description: 'The id of the requested correction'

      security [{ token: [] }, { bearerAuth: [] }]

      response '200', 'Success' do
        schema JsonApiHelper.resource_schema(
          'correction',
          meta: Schemas::Helpers.object_of({
            last_modified: { type: :string }
          })
        )
        let(:id) { RecordCorrection.first.id }
        let(:token) { user.token }

        run_test!
      end

      response '401', 'Invalid credentials' do
        schema Schemas::Helpers.error_schema
        let(:token) { 'invalid' }
        let(:id) { RecordCorrection.first.id }
        run_test!
      end

      response '404', 'Not found' do
        schema Schemas::Helpers.error_schema
        let(:token) { user.token }
        let(:id) { 'does-not-exist' }
        run_test!
      end

      response_too_many_requests do
        let(:id) { RecordCorrection.first.id }
      end
    end

    patch 'Change a pending correction' do
      tags 'Corrections'
      consumes 'application/json'
      produces 'application/json'
      description 'Change a correction that is still pending. Only its author or an admin can. The fields left out keep their value; `correction` is replaced as a whole.'
      operationId 'updateCorrection'
      parameter name: :id, required: true, in: :path, type: :string, description: 'The id of the correction'
      parameter name: :revision, required: false, in: :body, schema: Schemas::V1::RecordCorrectionReview.update_request_body

      security [{ token: [] }, { bearerAuth: [] }]

      let(:pending) do
        create(:record_correction, user: user, record: Species.friendly.find('abies-alba'), correction_json: { growth_rate: 'Slow' }.to_json)
      end
      let(:id) { pending.id }
      let(:revision) { { notes: 'Page 12 of the flora', correction: { maximum_height_value: 6100, maximum_height_unit: 'cm' } } }
      let(:token) { user.token }

      response '200', 'The changed correction' do
        schema JsonApiHelper.resource_schema(
          'correction',
          meta: Schemas::Helpers.object_of({
            last_modified: { type: :string }
          })
        )
        run_test!
      end

      response '401', 'Invalid credentials' do
        schema Schemas::Helpers.error_schema
        let(:token) { 'invalid' }
        run_test!
      end

      response '403', 'Neither the author nor an admin' do
        schema Schemas::Helpers.error_schema
        let(:token) { create(:user).token }
        run_test!
      end

      response '404', 'Not found' do
        schema Schemas::Helpers.error_schema
        let(:id) { 'does-not-exist' }
        run_test!
      end

      response '409', 'Already accepted or rejected' do
        schema Schemas::Helpers.error_schema
        before { pending.reject! }
        run_test!
      end

      response '422', 'Invalid parameters' do
        schema Schemas::Helpers.error_schema
        let(:revision) { { correction: { hello: 'world' } } }
        run_test!
      end

      response_too_many_requests
    end
  end

  path '/corrections/{id}/accept' do

    post 'Accept a correction' do
      tags 'Corrections'
      consumes 'application/json'
      produces 'application/json'
      description 'Apply a pending correction to its record and mark it accepted. Admin accounts only. The values are recorded under the source `data`; when a stronger source already gives one of them, nothing is written, the answer is 422 and the correction stays pending.'
      operationId 'acceptCorrection'
      parameter name: :id, required: true, in: :path, type: :string, description: 'The id of the correction'
      parameter name: :review, required: false, in: :body, schema: Schemas::V1::RecordCorrectionReview.review_request_body

      security [{ token: [] }, { bearerAuth: [] }]

      let(:pending) do
        create(:record_correction, record: Species.friendly.find('abies-alba'), correction_json: { growth_rate: 'Slow' }.to_json)
      end
      let(:id) { pending.id }
      let(:review) { { comment: 'Checked against the flora' } }
      let(:token) { create(:admin).token }

      response '200', 'The decided correction' do
        schema JsonApiHelper.resource_schema(
          'correction',
          meta: Schemas::Helpers.object_of({
            last_modified: { type: :string }
          })
        )
        run_test!
      end

      response '401', 'Invalid credentials' do
        schema Schemas::Helpers.error_schema
        let(:token) { 'invalid' }
        run_test!
      end

      response '403', 'Not an admin account' do
        schema Schemas::Helpers.error_schema
        let(:token) { user.token }
        run_test!
      end

      response '404', 'Not found' do
        schema Schemas::Helpers.error_schema
        let(:id) { 'does-not-exist' }
        run_test!
      end

      response '409', 'Already accepted or rejected' do
        schema Schemas::Helpers.error_schema
        before { pending.reject! }
        run_test!
      end

      response '422', 'The correction cannot be applied: it stays pending' do
        schema Schemas::Helpers.error_schema
        before { pending.update!(change_type: :deletion) }
        run_test!
      end

      response_too_many_requests
    end
  end

  path '/corrections/{id}/reject' do

    post 'Reject a correction' do
      tags 'Corrections'
      consumes 'application/json'
      produces 'application/json'
      description 'Mark a pending correction rejected, without touching the record. Admin accounts only.'
      operationId 'rejectCorrection'
      parameter name: :id, required: true, in: :path, type: :string, description: 'The id of the correction'
      parameter name: :review, required: false, in: :body, schema: Schemas::V1::RecordCorrectionReview.review_request_body

      security [{ token: [] }, { bearerAuth: [] }]

      let(:pending) do
        create(:record_correction, record: Species.friendly.find('abies-alba'), correction_json: { growth_rate: 'Slow' }.to_json)
      end
      let(:id) { pending.id }
      let(:review) { { comment: 'Checked against the flora' } }
      let(:token) { create(:admin).token }

      response '200', 'The decided correction' do
        schema JsonApiHelper.resource_schema(
          'correction',
          meta: Schemas::Helpers.object_of({
            last_modified: { type: :string }
          })
        )
        run_test!
      end

      response '401', 'Invalid credentials' do
        schema Schemas::Helpers.error_schema
        let(:token) { 'invalid' }
        run_test!
      end

      response '403', 'Not an admin account' do
        schema Schemas::Helpers.error_schema
        let(:token) { user.token }
        run_test!
      end

      response '404', 'Not found' do
        schema Schemas::Helpers.error_schema
        let(:id) { 'does-not-exist' }
        run_test!
      end

      response '409', 'Already accepted or rejected' do
        schema Schemas::Helpers.error_schema
        before { pending.reject! }
        run_test!
      end

      response '422', 'Invalid comment' do
        schema Schemas::Helpers.error_schema
        let(:review) { { comment: 'a' * 2_001 } }
        run_test!
      end

      response_too_many_requests
    end
  end

  path '/corrections/{record_type}/{record_id}' do

    post 'Submit a correction' do

      # correctionSchema = {
      #   type: :object,
      #   properties: {
      #     correction: {
      #       type: 'object',
      #       example: 'The flower color is red',
      #       description: 'An optional note about the incorrect data'
      #     }
      #   }
      # }

      tags 'Corrections'
      consumes 'application/json'
      produces 'application/json'
      description 'Submit a new correction for the given record, that will be reviewed and merged into the database. See [Complete our data](/docs/advanced/complete-data) to get started.'
      operationId 'createCorrection'
      parameter name: :correction, required: false, in: :body, schema: Schemas::Helpers.schema_href(schema: 'request_body_correction')
      parameter name: :record_type, required: true, in: :path, schema: { type: :string, enum: Api::V1::RecordCorrectionsController::CORRECTABLE_TYPES.keys },
                description: 'The type of record being corrected'
      parameter name: :record_id, required: true, in: :path, type: :string, description: 'The id or the slug of the record being corrected'

      security [{ token: [] }, { bearerAuth: [] }]

      response '201', 'Success' do
        schema JsonApiHelper.resource_schema(
          'correction',
          meta: Schemas::Helpers.object_of({
            last_modified: { type: :string }
          })
        )
        let(:record_type) { 'species' }
        let(:record_id) { Species.friendly.find('abies-alba').id }
        let(:correction) do
          {
            notes: 'This tree can grows up to 68 meters',
            source_type: :external,
            source_reference: 'https://conifersociety.org/conifers/abies-alba/',
            correction: {
              maximum_height_value: 6800,
              maximum_height_unit: 'cm'
            }
          }
        end
        let(:token) { user.token }

        run_test!
      end

      response '422', 'Invalid parameters' do
        schema Schemas::Helpers.error_schema
        let(:record_type) { 'species' }
        let(:record_id) { Species.where.not(maximum_height_cm: nil).first.id }
        let(:correction) { { hello: :world } }
        let(:token) { user.token }

        run_test!
      end

      response '401', 'Invalid credentials' do
        schema Schemas::Helpers.error_schema
        let(:token) { 'invalid' }
        let(:record_type) { 'species' }
        let(:record_id) { Species.where.not(maximum_height_cm: nil).first.id }
        run_test!
      end

      response '404', 'Not found' do
        schema Schemas::Helpers.error_schema
        let(:token) { user.token }
        let(:record_type) { 'species' }
        let(:record_id) { 'does-not-exist' }
        run_test!
      end

      response_too_many_requests do
        let(:record_type) { 'species' }
        let(:record_id) { Species.where.not(maximum_height_cm: nil).first.id }
      end
    end
  end

  path '/corrections/mine' do

    get 'List your own corrections' do
      tags 'Corrections'
      consumes 'application/json'
      produces 'application/json'
      description 'The corrections submitted by the account the token belongs to'
      operationId 'listMyCorrections'
      security [{ token: [] }, { bearerAuth: [] }]

      parameters :filter_corrections, :order_corrections, :page, :per_page

      response '200', 'Success' do
        schema JsonApiHelper.array_schema(
          'correction',
          links: Schemas::Helpers.pagination_links,
          meta: Schemas::Helpers.pagination_meta
        )
        let(:token) { user.token }
        run_test!
      end

      response '401', 'Invalid credentials' do
        schema Schemas::Helpers.error_schema
        let(:token) { 'invalid' }
        run_test!
      end

      response '400', 'Unknown filter, filter_not, order or range key, or invalid filter value' do
        schema Schemas::Helpers.error_schema
        let(:token) { user.token }
        let(:filter) { { not_a_field: 'x' } }
        run_test!
      end

      response_too_many_requests
    end
  end

end
