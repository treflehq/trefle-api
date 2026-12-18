# `vegetable` was false on some 360,000 species and on most plants with
# nothing behind it: the 2022 import and the plants column default wrote
# "not a vegetable" where nothing was known, and `edible`, derived from it,
# said "not edible" on 489,000 species (#351). This empties those values so
# the API serves null, meaning unknown, and keeps false for a sourced claim.
#
# - species.vegetable: false with no active `vegetable` fact becomes NULL. A
#   species whose value an active fact supports keeps it. Each emptied value
#   leaves a rejected `legacy` fact with the reason, as any value withdrawn
#   from a column does, and the completion ratio is recomputed (a false
#   counted as a filled field).
# - plants.vegetable: false becomes NULL unless the main species keeps a
#   sourced false.
# - species.edible, the cache of Species#edibility: false becomes NULL (the
#   definition is never false), and a row the definition says is edible but
#   the cache missed is set to true.
#
# The search index holds the old values: reindex the species after a real
# run. Replayable (a second run finds nothing to empty); dry run by default.
module Migrators
  class UnsourcedVegetable

    SOURCE = Traits::LEGACY_SOURCE
    NOTE = 'false was a default of the 2022 import, not a recorded value: emptied as unknown (trefle-api#351)'.freeze
    BATCH_SIZE = 5_000

    Result = Struct.new(:species_false, :species_kept_sourced, :species_emptied, :plants_false, :plants_kept_sourced,
                        :plants_emptied, :edible_false_emptied, :edible_true_set, keyword_init: true)

    def self.run(dry_run: true)
      new.run(dry_run: dry_run)
    end

    def run(dry_run: true)
      result = count
      unless dry_run
        result.species_emptied = empty_species!
        result.plants_emptied = empty_plants!
        result.edible_false_emptied, result.edible_true_set = align_edible!
      end
      Rails.logger.info("[UnsourcedVegetable]#{' DRY RUN' if dry_run} #{result.to_h}")
      result
    end

    private

    def count
      species_false = ::Species.where(vegetable: false)
      plants_false = ::Plant.where(vegetable: false)
      Result.new(
        species_false: species_false.count,
        species_kept_sourced: species_false.count - unsourced_species.count,
        species_emptied: unsourced_species.count,
        plants_false: plants_false.count,
        plants_kept_sourced: plants_false.count - unsourced_plants.count,
        plants_emptied: unsourced_plants.count,
        edible_false_emptied: ::Species.where(edible: false).count,
        edible_true_set: edible_missed.count
      )
    end

    # The live state is read again here, at write time: a value an import or a
    # reviewer sourced since the dry run is not touched.
    def unsourced_species
      ::Species.where(vegetable: false).where(<<~SQL.squish, active: ::SpeciesFact.statuses[:active])
        NOT EXISTS (SELECT 1 FROM species_facts f
                    WHERE f.species_id = species.id AND f.attribute_name = 'vegetable' AND f.status = :active)
      SQL
    end

    def unsourced_plants
      ::Plant.where(vegetable: false).where(<<~SQL.squish, active: ::SpeciesFact.statuses[:active])
        plants.main_species_id IS NULL OR NOT EXISTS (
          SELECT 1 FROM species s JOIN species_facts f ON f.species_id = s.id
          WHERE s.id = plants.main_species_id AND s.vegetable = FALSE
            AND f.attribute_name = 'vegetable' AND f.status = :active)
      SQL
    end

    def edible_missed
      ::Species.where(::Species::EDIBLE_SQL).where('species.edible IS NOT TRUE')
    end

    # rubocop:disable Rails/SkipsModelValidations -- structural: one column back to unknown, with its trail
    def empty_species!
      emptied = 0
      unsourced_species.select(:id).find_in_batches(batch_size: BATCH_SIZE) do |batch|
        ids = batch.map(&:id)
        ::Species.transaction do
          ::SpeciesFact.insert_all(ids.map {|id| rejected_fact(id) })
          emptied += ::Species.where(id: ids, vegetable: false).update_all(vegetable: nil)
        end
        recompute_completion(ids)
      end
      emptied
    end

    def empty_plants!
      unsourced_plants.in_batches(of: BATCH_SIZE).sum {|batch| batch.update_all(vegetable: nil) }
    end

    def align_edible!
      emptied = ::Species.where(edible: false).in_batches(of: BATCH_SIZE).sum {|batch| batch.update_all(edible: nil) }
      set = edible_missed.in_batches(of: BATCH_SIZE).sum {|batch| batch.update_all(edible: true) }
      [emptied, set]
    end

    def recompute_completion(ids)
      ::Species.where(id: ids).find_each do |species|
        ratio = species.current_completion_percentage
        species.update_columns(completion_ratio: ratio, complete_data: ratio > 50)
      end
    end
    # rubocop:enable Rails/SkipsModelValidations

    def rejected_fact(species_id)
      {
        species_id: species_id, attribute_name: 'vegetable', source: SOURCE, value: 'false',
        evidence_type: ::SpeciesFact.evidence_types[:reported], status: ::SpeciesFact.statuses[:rejected],
        notes: NOTE
      }
    end

  end
end
