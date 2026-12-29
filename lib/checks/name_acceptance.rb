module Checks
  # Is our scientific name the accepted one?
  #
  # Most species already carry the answer: those linked to WCVP (source
  # `powo`) or WFO got their status from the reference itself. For them the
  # check is local and cheap, and runs with the others in Checks.run_all.
  #
  # The species no reference holds locally (about 27,700 on the 2026-11-02
  # copy) are asked of POWO, then GBIF, by NameAcceptanceSweepWorker at its
  # own pace (remote: true). From Checks.run_all they are left unchecked.
  # POWO out of reach, GBIF is asked alone.
  #
  # The check only reports. A name absent from POWO and GBIF is not proof
  # of a bad name, so it never files a deletion; a source it cannot reach
  # leaves the species unchecked; and a rename or a merge is done by hand,
  # with the facts, images and synonyms moved along.
  class NameAcceptance < Check

    # A source that cannot be reached (see Lookup).
    class Unavailable < StandardError; end

    RANKS = %w[species ssp hybrid].freeze
    LINKED_SOURCES = %w[powo wfo].freeze

    def self.run(species_id, remote: false)
      c = new(species_id)
      result = c.run(remote: remote)
      c.close_and_resolve! if result.nil? && c.existing_check
      c
    end

    # Species no reference holds locally: the ones worth a network call.
    def self.unlinked_scope
      linked = ::ForeignSourcesPlant.joins(:foreign_source)
        .where(record_type: 'Species').where('lower(foreign_sources.slug) IN (?)', LINKED_SOURCES)
        .select(:record_id)
      ::Species.where(rank: RANKS).where.not(id: linked)
    end

    # nil: the name is accepted (an open report gets resolved).
    # UNCHECKED: nothing could be said; an open report stays as it is.
    # Anything else: a report was filed (or was already open).
    def run(remote: false)
      return unless RANKS.include?(@species.rank)

      linked? ? local_verdict : remote_verdict(remote)
    end

    def accept!(_user_id = nil)
      @existing_check.unable_to_accept!('a rename or a merge is done by hand, moving facts, images and synonyms along')
    end

    private

    def linked?
      @species.foreign_sources_plants.joins(:foreign_source)
        .exists?(['lower(foreign_sources.slug) IN (?)', LINKED_SOURCES])
    end

    def local_verdict
      return if @species.accepted_status?

      holder = accepted_holder
      return report("WCVP/WFO list '#{@species.scientific_name}' as a synonym of ##{holder.id} #{holder.scientific_name}") if holder
      return UNCHECKED if @species.status.nil? || @species.unknown_status?

      report("WCVP/WFO do not accept '#{@species.scientific_name}' (status: #{@species.status})")
    end

    # An accepted species of ours that holds this name as a synonym.
    def accepted_holder
      ::Species.where(id: ::Synonym.where(record_type: 'Species', name: @species.scientific_name).select(:record_id))
        .where.not(id: @species.id).where(status: :accepted).first
    end

    def remote_verdict(remote)
      return UNCHECKED unless remote

      answer = powo_or_unreachable || Lookup::Gbif.call(@species.scientific_name)
      if answer.nil?
        log("'#{@species.scientific_name}' is in neither POWO nor GBIF, left unchecked")
        return UNCHECKED
      end

      case answer[:status]
      when :accepted then nil
      when :synonym
        report("#{source_name(answer)} lists '#{@species.scientific_name}' as a synonym of #{answer[:accepted_name]}", answer[:reference])
      else
        report("#{source_name(answer)} does not accept '#{@species.scientific_name}'", answer[:reference])
      end
    rescue Unavailable => e
      log("unchecked, a source could not be reached: #{e.message}")
      UNCHECKED
    end

    # POWO out of reach (it answered 403 to the cluster on 2026-12-29) must
    # not leave GBIF unasked, nor count as an answer: GBIF decides alone, and
    # if it does not know the name either, the species stays unchecked.
    def powo_or_unreachable
      Lookup::Powo.call(@species.scientific_name)
    rescue Unavailable => e
      log("POWO could not be reached, asking GBIF only: #{e.message}")
      nil
    end

    def source_name(answer)
      answer[:reference].to_s.include?('kew.org') ? 'POWO' : 'GBIF'
    end

    def report(notes, reference = nil)
      return :reported if @existing_check&.reload&.pending_change_status?

      get_or_create_warning_for_record(
        {
          notes: notes,
          change_type: :update,
          source_type: reference ? :external : :report,
          source_reference: reference
        }.compact
      )
      :reported
    end

  end
end
