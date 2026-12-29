require 'rails_helper'

describe 'Reviewing corrections through the API', type: :request do
  let(:species) { Species.friendly.find('abies-alba') }
  let(:author) { create(:user) }
  let(:admin) { create(:admin) }
  let(:values) { { growth_rate: 'Slow' } }
  let(:correction) { create(:record_correction, record: species, user: author, correction_json: values.to_json) }

  def body
    JSON.parse(response.body)
  end

  def call(verb, action = nil, as: admin, **params)
    send(verb, ['/api/v1/corrections', correction.id, action].compact.join('/'),
         params: params, headers: { 'Authorization' => "Bearer #{as.token}" }, as: :json)
  end

  def fact(source, value, attribute: 'growth_rate')
    SpeciesFact.record!(species: species, attribute_name: attribute, source: source, value: value)
  end

  before { species.update_columns(growth_rate: 'Rapid') }

  describe 'accept' do
    it 'applies the values under the source data, with the comment and the reviewer' do
      call(:post, :accept, comment: ' Flora Iberica, vol. 1 ')

      expect(response).to have_http_status(:ok)
      expect(body['data']).to include('change_status' => 'accepted', 'accepted_by' => admin.id, 'review_comment' => 'Flora Iberica, vol. 1')
      expect(body['data']['decided_at']).to be_present
      expect(species.reload.growth_rate).to eq('Slow')
      expect(species.species_facts.active_status.for_attribute('growth_rate').pluck(:source)).to eq(['data'])
    end

    it 'replaces the value of a dataset' do
      fact('try', 'Rapid')

      call(:post, :accept)

      expect(species.reload.growth_rate).to eq('Slow')
    end

    it 'writes nothing at all when a person reviewed one of the values' do
      fact('community', 'Rapid')
      correction.update!(correction_json: values.merge(growth_habit: 'Tree-like').to_json)
      habit = species.growth_habit

      call(:post, :accept, comment: 'ok')

      expect(response).to have_http_status(:unprocessable_entity)
      expect(body['message']).to include('growth_rate: a stronger source already gives a value')
      expect(species.reload).to have_attributes(growth_rate: 'Rapid', growth_habit: habit)
      expect(correction.reload).to have_attributes(change_status: 'pending', review_comment: nil)
    end

    it 'refuses an implausible value instead of accepting without writing it' do
      correction.update!(correction_json: { maximum_height_value: 99_000, maximum_height_unit: 'cm' }.to_json)

      call(:post, :accept)

      expect(response).to have_http_status(:unprocessable_entity)
      expect(body['message']).to include('maximum_height_cm: implausible')
      expect(correction.reload).to be_pending_change_status
    end

    it 'renames a species, and keeps the old name as a synonym' do
      new_name = "#{species.genus.name} correcta"
      old_name = species.scientific_name
      correction.update!(correction_json: { scientific_name: new_name }.to_json)

      call(:post, :accept)

      expect(response).to have_http_status(:ok)
      expect(species.reload.scientific_name).to eq(new_name)
      expect(Synonym.where(name: old_name)).to exist
    end

    it 'refuses a report, which carries no value' do
      correction.update!(correction_json: nil)

      call(:post, :accept)

      expect(response).to have_http_status(:unprocessable_entity)
      expect(body['message']).to include('no value to apply')
    end

    it 'leaves the deletions and the checks to the admin' do
      correction.update!(warning_type: 'Checks::NameAcceptance')
      call(:post, :accept)
      expect(response).to have_http_status(:unprocessable_entity)

      correction.update!(warning_type: nil, change_type: :deletion)
      call(:post, :accept)
      expect(response).to have_http_status(:unprocessable_entity)
      expect(Species.exists?(species.id)).to be(true)
    end
  end

  describe 'reject' do
    it 'records the comment and leaves the species alone' do
      call(:post, :reject, comment: 'The page gives another species')

      expect(response).to have_http_status(:ok)
      expect(body['data']).to include('change_status' => 'rejected', 'review_comment' => 'The page gives another species')
      expect(species.reload.growth_rate).to eq('Rapid')
    end
  end

  %i[accept reject].each do |action|
    it "answers 403 to #{action} from the author, and from an admin's browser token" do
      call(:post, action, as: author)
      expect(response).to have_http_status(:forbidden)

      jwt = Auth::JsonWebToken.new(user: admin, origin: 'https://example.org', ip: nil).token
      post "/api/v1/corrections/#{correction.id}/#{action}", headers: { 'Authorization' => "Bearer #{jwt}" }
      expect(response).to have_http_status(:forbidden)
      expect(correction.reload).to be_pending_change_status
    end

    it "answers 409 to #{action} on a decided correction" do
      correction.reject!

      call(:post, action, comment: 'again')

      expect(response).to have_http_status(:conflict)
      expect(correction.reload.review_comment).to be_nil
    end
  end

  describe 'update' do
    it 'changes only the fields sent' do
      correction.update!(notes: 'kept')

      call(:patch, as: author, source_reference: 'https://doi.org/10.1/x')

      expect(response).to have_http_status(:ok)
      expect(body['data']).to include('source_reference' => 'https://doi.org/10.1/x', 'notes' => 'kept')
      expect(body['data']['correction']).to eq('growth_rate' => 'Slow')
    end

    it 'replaces the values, with their diff, and keeps the author when an admin does it' do
      call(:patch, correction: { growth_rate: 'Moderate' })

      expect(response).to have_http_status(:ok)
      expect(body['data']).to include('user_id' => author.id)
      expect(body['data']['changes']['growth_rate']).to eq(%w[Rapid Moderate])
      expect(species.reload.growth_rate).to eq('Rapid')
    end

    it 'refuses unknown fields, an unknown source type and an empty change' do
      [{ correction: { nope: 1 } }, { source_type: 'banana' }, {}].each do |params|
        call(:patch, **params)
        expect(response).to have_http_status(:unprocessable_entity), params.inspect
      end
      expect(correction.reload.correction_json).to eq(values.to_json)
    end

    it 'cannot decide the correction' do
      call(:patch, as: author, notes: 'x', change_status: 'accepted', accepted_by: author.id)

      expect(correction.reload).to have_attributes(change_status: 'pending', accepted_by: nil)
    end
  end

  describe 'the list' do
    it 'pages through the whole queue, oldest first, with the right total' do
      ids = Array.new(5) { create(:record_correction, user: author).id }
      seen = (1..3).flat_map do |page|
        get '/api/v1/corrections', params: { token: author.token, filter: { user_id: author.id, change_status: 'pending' },
                                             order: { id: 'asc' }, per_page: 2, page: page }
        expect(body['meta']['total']).to eq(5)
        body['data'].map {|c| c['id'] }
      end

      expect(seen).to eq(ids)
    end

    it 'sorts the newest first when asked to' do
      ids = Array.new(3) { create(:record_correction, user: author).id }

      get '/api/v1/corrections', params: { token: author.token, filter: { user_id: author.id }, order: { created_at: 'desc' } }

      expect(body['data'].map {|c| c['id'] }).to eq(ids.reverse)
    end
  end
end
