require 'rails_helper'

RSpec.describe Checks do
  let(:species) { Species.friendly.find('abies-alba') }

  describe Checks::GenusName do
    it 'creates a pending warning when the name does not match the genus' do
      species.update_columns(genus_id: Genus.find_by!(name: 'Abelia').id, genus_name: 'Abelia')

      expect { described_class.run(species.id) }.to change(RecordCorrection, :count).by(1)

      warning = RecordCorrection.find_by(warning_type: 'Checks::GenusName')
      expect(warning).to be_pending_change_status
      expect(warning.record).to eq(species)
    end

    it 'does nothing when the name matches the genus' do
      expect { described_class.run(species.id) }.not_to change(RecordCorrection, :count)
    end

    it 'proposes a re-link, not a rename, when the name points at a genus we hold' do
      species.update_columns(genus_id: Genus.find_by!(name: 'Abelia').id, genus_name: 'Abelia')

      described_class.run(species.id)

      warning = RecordCorrection.find_by(warning_type: 'Checks::GenusName')
      expect(JSON.parse(warning.correction_json)).to eq('genus' => 'Abies')
      expect(JSON.parse(warning.change_notes)).to include('genus_id')
      expect(warning.notes).to include('Expected a re-link to Abies')
    end

    it 'proposes the rename when no genus of that name exists' do
      species.update_columns(scientific_name: 'Abiess alba', genus_name: 'Abies')

      described_class.run(species.id)

      warning = RecordCorrection.find_by(warning_type: 'Checks::GenusName')
      expect(JSON.parse(warning.correction_json)).to eq('scientific_name' => 'Abies alba')
    end

    it 'resolves an outstanding warning once the data is fixed' do
      species.update_columns(genus_id: Genus.find_by!(name: 'Abelia').id, genus_name: 'Abelia')
      described_class.run(species.id)
      warning = RecordCorrection.find_by(warning_type: 'Checks::GenusName')

      species.update_columns(genus_id: Genus.find_by!(name: 'Abies').id, genus_name: 'Abies')
      described_class.run(species.id)

      expect(warning.reload).not_to be_pending_change_status
    end
  end

  describe Checks::GenusSpecies do
    it 'flags a species whose name is a bare genus for deletion' do
      species.update_columns(scientific_name: 'Abies')

      expect { described_class.run(species.id) }.to change(RecordCorrection, :count).by(1)

      warning = RecordCorrection.find_by(warning_type: 'Checks::GenusSpecies')
      expect(warning).to be_deletion_change_type
    end

    it 'ignores a well formed binomial name' do
      expect { described_class.run(species.id) }.not_to change(RecordCorrection, :count)
    end
  end

  describe Checks::ScientificNameFormat do
    it 'flags a name carrying its authorship' do
      species.update_columns(scientific_name: 'Abies alba Mill.', author: 'Mill.')

      expect { described_class.run(species.id) }.to change(RecordCorrection, :count).by(1)
    end

    it 'accepts a clean name' do
      expect { described_class.run(species.id) }.not_to change(RecordCorrection, :count)
    end

    it 'applies the formatted name when the stored diff is empty' do
      species.update_columns(scientific_name: 'Abies alba Mill.', author: 'Mill.')
      warning = described_class.run(species.id).existing_check || RecordCorrection.find_by!(warning_type: 'Checks::ScientificNameFormat')
      warning.update_columns(change_notes: '{}')

      warning.accept!

      expect(warning.reload).to be_accepted_change_status
      expect(species.reload.scientific_name).to eq('Abies alba')
    end
  end

  describe Checks::NameAcceptance do
    it 'flags a name unknown to both POWO and GBIF for deletion' do
      allow(Resolver::Powo).to receive(:resolve_hash).and_return(nil)
      allow(Resolver::Gbif).to receive(:resolve_hash).and_return(nil)

      expect { described_class.run(species.id) }.to change(RecordCorrection, :count).by(1)
      expect(RecordCorrection.find_by(warning_type: 'Checks::NameAcceptance')).to be_deletion_change_type
    end

    it 'suggests the accepted POWO name when it differs' do
      allow(Resolver::Powo).to receive(:resolve_hash).and_return(
        scientific_name: 'Abies nordmanniana', rank: 'species', author: 'Spach', source_powo: '123-1'
      )
      allow(Resolver::Gbif).to receive(:resolve_hash).and_return(nil)

      expect { described_class.run(species.id) }.to change(RecordCorrection, :count).by(1)

      warning = RecordCorrection.find_by(warning_type: 'Checks::NameAcceptance')
      expect(warning.notes).to include('Abies nordmanniana')
      expect(warning).to be_external_source_type
    end

    it 'does nothing when POWO agrees with our name' do
      allow(Resolver::Powo).to receive(:resolve_hash).and_return(scientific_name: 'Abies alba')

      expect { described_class.run(species.id) }.not_to change(RecordCorrection, :count)
    end
  end

  describe Checks::SpeciesDuplicates do
    let(:duplicate) { Species.friendly.find('abies-sylvestris') }

    before do
      duplicate.update_columns(token: species.token)
    end

    it 'reports the pair on the newer record and destroys nothing' do
      older, newer = [species, duplicate].sort_by(&:id)

      expect { described_class.report_all }.to change(RecordCorrection, :count).by(1)

      warning = RecordCorrection.find_by!(warning_type: 'Checks::SpeciesDuplicates')
      expect(warning.record).to eq(newer)
      expect(warning.notes).to include("##{older.id}")
      expect(Species.exists?(older.id)).to be(true)
      expect(Species.exists?(newer.id)).to be(true)
    end

    it 'does not file the same pair twice' do
      described_class.report_all

      expect { described_class.report_all }.not_to change(RecordCorrection, :count)
    end

    it 'does not report again a pair a person rejected' do
      described_class.report_all
      RecordCorrection.find_by!(warning_type: 'Checks::SpeciesDuplicates').update!(change_status: :rejected)

      expect { described_class.report_all }.not_to change(RecordCorrection, :count)
    end

    it 'refuses to be accepted, so a merge stays manual' do
      described_class.report_all
      warning = RecordCorrection.find_by!(warning_type: 'Checks::SpeciesDuplicates')

      expect { warning.accept! }.not_to change(Species, :count)
      expect(warning.reload).to be_pending_change_status
      expect(warning.notes).to include('merged by hand')
    end

    it 'resolves the report once the twin is gone' do
      described_class.report_all
      older, newer = [species, duplicate].sort_by(&:id)
      older.update_columns(token: 'something-else')

      described_class.run(newer.id)

      expect(RecordCorrection.find_by!(warning_type: 'Checks::SpeciesDuplicates')).to be_accepted_change_status
    end
  end
end
