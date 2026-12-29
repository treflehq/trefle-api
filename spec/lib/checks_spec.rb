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
    let(:powo_url) { %r{\Ahttps://powo\.science\.kew\.org/api/2/search} }
    let(:gbif_match_url) { %r{\Ahttps://api\.gbif\.org/v1/species/match} }

    def link_to(slug)
      source = ForeignSource.find_by('lower(slug) = ?', slug) || ForeignSource.create!(name: slug.upcase, slug: slug, url: 'https://example.org')
      ForeignSourcesPlant.create!(record: species, foreign_source: source, fid: "#{slug}-#{species.id}")
    end

    def powo_answers(*results)
      stub_request(:get, powo_url).to_return(status: 200, body: { results: results }.to_json, headers: { 'Content-Type' => 'application/json' })
    end

    def gbif_answers(body)
      stub_request(:get, gbif_match_url).to_return(status: 200, body: body.to_json, headers: { 'Content-Type' => 'application/json' })
    end

    def warning
      RecordCorrection.find_by(warning_type: 'Checks::NameAcceptance')
    end

    context 'with a species linked to WCVP' do
      before { link_to('powo') }

      it 'trusts an accepted status, without a request' do
        species.update_columns(status: Species.statuses[:accepted])

        expect { described_class.run(species.id) }.not_to change(RecordCorrection, :count)
      end

      it 'reports a status the reference does not accept' do
        species.update_columns(status: Species.statuses[:doubtful])

        expect { described_class.run(species.id) }.to change(RecordCorrection, :count).by(1)
        expect(warning.notes).to include('status: doubtful')
        expect(warning).to be_update_change_type
      end

      it 'names the accepted species that holds our name as a synonym' do
        holder = Species.friendly.find('abies-sylvestris')
        holder.update_columns(status: Species.statuses[:accepted])
        Synonym.create!(record: holder, name: species.scientific_name)
        species.update_columns(status: Species.statuses[:rejected])

        described_class.run(species.id)

        expect(warning.notes).to include("##{holder.id}")
      end

      it 'leaves an unknown status unchecked' do
        species.update_columns(status: Species.statuses[:unknown])

        expect { described_class.run(species.id) }.not_to change(RecordCorrection, :count)
      end

      it 'refuses to be accepted: a rename or a merge is done by hand' do
        species.update_columns(status: Species.statuses[:doubtful])
        described_class.run(species.id)

        expect { warning.accept! }.not_to(change { species.reload.attributes })
        expect(warning.reload).to be_pending_change_status
        expect(warning.notes).to include('by hand')
      end
    end

    context 'with a species no reference holds locally' do
      it 'stays local in the sweep of every check: no request, no report' do
        expect { Checks.run_all(species.id) }.not_to change(RecordCorrection, :count)
        expect(a_request(:get, powo_url)).not_to have_been_made
      end

      it 'does nothing when POWO has our exact name as accepted' do
        powo_answers({ name: species.scientific_name, accepted: true, kingdom: 'Plantae', fqId: 'urn:1' })

        expect { described_class.run(species.id, remote: true) }.not_to change(RecordCorrection, :count)
      end

      it 'reports the accepted name POWO gives for a synonym' do
        powo_answers({ name: species.scientific_name, accepted: false, kingdom: 'Plantae', fqId: 'urn:2',
                       synonymOf: { name: 'Abies nordmanniana', accepted: true } })

        described_class.run(species.id, remote: true)

        expect(warning.notes).to include('POWO').and include('Abies nordmanniana')
        expect(warning).to be_external_source_type
        expect(warning.source_reference).to include('urn:2')
      end

      it 'ignores a POWO hit that is not our name, then asks GBIF' do
        powo_answers({ name: "#{species.scientific_name} subsp. other", accepted: true, kingdom: 'Plantae', fqId: 'urn:3' })
        gbif_answers(matchType: 'EXACT', kingdom: 'Plantae', canonicalName: species.scientific_name, status: 'ACCEPTED', usageKey: 1)

        expect { described_class.run(species.id, remote: true) }.not_to change(RecordCorrection, :count)
        expect(a_request(:get, gbif_match_url)).to have_been_made
      end

      it 'reports the accepted name GBIF gives for a synonym' do
        powo_answers
        gbif_answers(matchType: 'EXACT', kingdom: 'Plantae', canonicalName: species.scientific_name, status: 'SYNONYM', usageKey: 5, acceptedUsageKey: 6)
        stub_request(:get, 'https://api.gbif.org/v1/species/6')
          .to_return(status: 200, body: { canonicalName: 'Abies nordmanniana' }.to_json, headers: { 'Content-Type' => 'application/json' })

        described_class.run(species.id, remote: true)

        expect(warning.notes).to include('GBIF').and include('Abies nordmanniana')
      end

      it 'files nothing, and never a deletion, for a name neither source knows' do
        powo_answers
        gbif_answers(matchType: 'NONE')

        expect { described_class.run(species.id, remote: true) }.not_to change(RecordCorrection, :count)
      end

      it 'leaves the species unchecked, and an open report open, when POWO and GBIF are out of reach' do
        species.update_columns(status: Species.statuses[:doubtful])
        link = link_to('powo')
        described_class.run(species.id)
        link.destroy!
        stub_request(:get, powo_url).to_return(status: 503)
        stub_request(:get, gbif_match_url).to_return(status: 503)

        expect { described_class.run(species.id, remote: true) }.not_to change(RecordCorrection, :count)
        expect(warning.reload).to be_pending_change_status
      end

      it 'treats a timeout as out of reach' do
        stub_request(:get, powo_url).to_timeout
        stub_request(:get, gbif_match_url).to_timeout

        expect { described_class.run(species.id, remote: true) }.not_to change(RecordCorrection, :count)
      end

      context 'when POWO refuses the request' do
        before { stub_request(:get, powo_url).to_return(status: 403) }

        it 'asks GBIF, and reports what GBIF says' do
          gbif_answers(matchType: 'EXACT', kingdom: 'Plantae', canonicalName: species.scientific_name, status: 'SYNONYM', usageKey: 5, acceptedUsageKey: 6)
          stub_request(:get, 'https://api.gbif.org/v1/species/6')
            .to_return(status: 200, body: { canonicalName: 'Abies nordmanniana' }.to_json, headers: { 'Content-Type' => 'application/json' })

          described_class.run(species.id, remote: true)

          expect(warning.notes).to include('GBIF').and include('Abies nordmanniana')
        end

        it 'files nothing on POWO alone: a name GBIF does not know stays unchecked' do
          gbif_answers(matchType: 'NONE')

          expect { described_class.run(species.id, remote: true) }.not_to change(RecordCorrection, :count)
        end

        it 'files nothing when GBIF accepts the name' do
          gbif_answers(matchType: 'EXACT', kingdom: 'Plantae', canonicalName: species.scientific_name, status: 'ACCEPTED', usageKey: 1)

          expect { described_class.run(species.id, remote: true) }.not_to change(RecordCorrection, :count)
          expect(a_request(:get, gbif_match_url)).to have_been_made
        end
      end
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
