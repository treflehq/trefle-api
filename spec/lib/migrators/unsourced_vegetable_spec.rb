require 'rails_helper'

RSpec.describe Migrators::UnsourcedVegetable do
  # The shared seeds hold other species: every check reads the fixtures.
  let!(:unsourced) { create(:species, vegetable: false) }
  let!(:sourced) { create(:species, vegetable: false) }
  let!(:crop) { create(:species, vegetable: true) }
  let!(:forage) { create(:species, edible_part: [:leaves]) }

  before do
    SpeciesFact.record!(species: sourced, attribute_name: 'vegetable', source: 'merged_from_synonym', value: false)
    # The 2022 state: the edible cache written false from the false vegetable.
    Species.where(id: [unsourced.id, sourced.id]).update_all(edible: false)
  end

  def vegetable(species)
    species.reload.vegetable
  end

  it 'empties an unsourced false and keeps a false a fact supports' do
    described_class.run(dry_run: false)

    expect(vegetable(unsourced)).to be_nil
    expect(vegetable(sourced)).to be(false)
    expect(vegetable(crop)).to be(true)
  end

  it 'leaves a rejected legacy fact as the trail of the emptied value' do
    described_class.run(dry_run: false)

    fact = unsourced.species_facts.for_attribute('vegetable').sole
    expect(fact).to have_attributes(source: 'legacy', value: 'false', status: 'rejected')
    expect(fact.notes).to include('#351')
  end

  it 'never serves edible: false from the cache' do
    described_class.run(dry_run: false)

    expect(unsourced.reload.edible).to be_nil
    expect(sourced.reload.edible).to be_nil
    expect(forage.reload.edible).to be(true)
  end

  it 'sets the cache where the definition says edible and the cache missed it' do
    Species.where(id: forage.id).update_all(edible: nil)

    described_class.run(dry_run: false)

    expect(forage.reload.edible).to be(true)
  end

  it 'recomputes the completion ratio, since a false counted as filled' do
    Species.where(id: unsourced.id).update_all(completion_ratio: 99)

    described_class.run(dry_run: false)

    expect(unsourced.reload.completion_ratio).to eq(unsourced.current_completion_percentage)
  end

  it 'empties an unsourced plant false, and keeps the one of a sourced main species' do
    Plant.where(id: unsourced.plant_id).update_all(vegetable: false, main_species_id: unsourced.id)
    Plant.where(id: sourced.plant_id).update_all(vegetable: false, main_species_id: sourced.id)

    described_class.run(dry_run: false)

    expect(Plant.find(unsourced.plant_id).vegetable).to be_nil
    expect(Plant.find(sourced.plant_id).vegetable).to be(false)
  end

  it 'counts but changes nothing on a dry run' do
    result = described_class.run

    expect(vegetable(unsourced)).to be(false)
    expect(unsourced.reload.edible).to be(false)
    expect(SpeciesFact.where(species: unsourced)).to be_empty
    expect(result.species_emptied).to be >= 1
    expect(result.species_kept_sourced).to be >= 1
  end

  it 'is replayable: a second run finds nothing to empty and writes no second trail' do
    described_class.run(dry_run: false)
    result = described_class.run(dry_run: false)

    expect(result.to_h).to include(species_emptied: 0, plants_emptied: 0, edible_false_emptied: 0, edible_true_set: 0)
    expect(unsourced.species_facts.for_attribute('vegetable').count).to eq(1)
  end
end
