require 'rails_helper'

# One definition of edible for the payload, the filter and the search index
# (Species#edibility, #351): true when an edible part is recorded or the
# species is a vegetable, null when nothing is known, never an unsourced false.
RSpec.describe 'Species edibility', type: :request do
  let(:user) { create(:user) }
  let!(:unknown) { create(:species) }
  let!(:forage) { create(:species, edible_part: [:leaves]) }
  let!(:crop) { create(:species, vegetable: true) }
  let(:names) { [unknown, forage, crop].map(&:scientific_name).join(',') }

  def get_json(path, params = {})
    get path, params: params.merge(token: user.token)
    JSON.parse(response.body)
  end

  def filtered(value)
    get_json('/api/v1/species', filter: { edible: value, scientific_name: names })['data'].map {|s| s['id'] }
  end

  it 'serializes a species with no edibility data as null, not false' do
    data = get_json("/api/v1/species/#{unknown.id}")['data']

    expect(data).to include('edible' => nil, 'vegetable' => nil)
  end

  it 'serializes a species with an edible part as edible' do
    expect(get_json("/api/v1/species/#{forage.id}")['data']).to include('edible' => true)
  end

  it 'filters on the same definition as the payload' do
    expect(filtered('true')).to contain_exactly(forage.id, crop.id)
    expect(filtered('false')).to be_empty
  end

  it 'agrees with the payload when the cached column has drifted' do
    Species.where(id: unknown.id).update_all(edible: false)
    Species.where(id: forage.id).update_all(edible: nil)

    expect(filtered('false')).to be_empty
    expect(filtered('true')).to include(forage.id)
    expect(get_json("/api/v1/species/#{unknown.id}")['data']['edible']).to be_nil
  end

  it 'indexes the definition, not the cached column' do
    expect(unknown.search_data[:edible]).to be_nil
    expect(forage.search_data[:edible]).to be(true)
  end

  it 'keeps the edible species first on order[edible]=desc, the unknown ones after' do
    ids = get_json('/api/v1/species', filter: { scientific_name: names }, order: { edible: 'desc' })['data'].map {|s| s['id'] }

    expect(ids.last).to eq(unknown.id)
  end

  it 'caches the definition on save, true or null' do
    expect(unknown.reload.edible).to be_nil
    expect(crop.reload.edible).to be(true)
  end
end
