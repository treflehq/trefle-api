module Checks
  # Two species that share a token are probably the same taxon written twice
  # (author string, hybrid sign, a stray rank). Which one to keep cannot be
  # decided from the names alone: a merge needs the reference to accept one
  # and not the other, and moves facts, images, synonyms and children with
  # it. So this check only reports: one pending correction per pair, filed on
  # the newer record, that a person resolves by merging by hand.
  #
  # It scans the whole table in one query, so it runs on its own schedule
  # (SpeciesDuplicatesWorker), not per species from Checks.run_all.
  class SpeciesDuplicates < Check

    PAIRS_SQL = <<~SQL.freeze
      SELECT s1.id AS kept_id, s2.id AS duplicate_id
      FROM species s1
      INNER JOIN species s2 ON s1.token = s2.token AND s1.id < s2.id
      WHERE s1.token IS NOT NULL AND s1.token <> ''
      ORDER BY s1.id, s2.id
    SQL

    def self.pairs
      ActiveRecord::Base.connection.select_rows(PAIRS_SQL).map {|a, b| [a.to_i, b.to_i] }
    end

    # Files a correction for every pair not already reported. Returns the
    # number of pairs found.
    def self.report_all
      found = pairs
      found.each {|older_id, newer_id| new(newer_id).report(older_id) }
      found.size
    end

    # Per-species entry point, so the check behaves like the others when
    # called by hand: reports the species' twins, resolves the warning when
    # it has none left.
    def run
      twins = ::Species.where(token: @species.token).where.not(id: @species.id).where('id < ?', @species.id)
      return if @species.token.blank? || twins.none?

      twins.pluck(:id).each {|id| report(id) }
    end

    def report(other_id)
      other = ::Species.find_by(id: other_id)
      return unless other
      # A person already said these two are distinct taxa.
      return if @existing_check&.rejected_change_status? && @existing_check.notes.to_s.include?("##{other.id}")

      get_or_create_warning_for_record(
        notes: "Same token (#{@species.token}) as ##{other.id} #{other.scientific_name}: " \
               "'#{@species.scientific_name}' is probably a duplicate. Merge by hand after checking the reference accepts one name and not the other.",
        change_type: :deletion
      )
    end

    # Never destroys anything: a duplicate is merged by hand, with
    # everything it holds moved to the kept record.
    def accept!(_user_id = nil)
      @existing_check.unable_to_accept!('duplicates are merged by hand, not by accepting the report')
    end

  end
end
