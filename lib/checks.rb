module Checks
  # Runs, for one species, every check that only relies on local data.
  # Checks::NameAcceptance is local for the species linked to WCVP or WFO and
  # leaves the others unchecked here; NameAcceptanceSweepWorker asks POWO and
  # GBIF about those at its own pace. Checks::SpeciesDuplicates scans the
  # whole table and runs daily on its own (SpeciesDuplicatesWorker).
  def self.run_all(species_id)
    [Checks::GenusName, Checks::GenusSpecies, Checks::ScientificNameFormat, Checks::PlausibleValues, Checks::FactDivergence, Checks::NameAcceptance].map do |check|
      check.run(species_id)
    end
  end
end
