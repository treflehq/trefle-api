require 'httparty'
require 'colorize'

module Ingester
  class IngesterException < RuntimeError

  end

  class Species

    # Data is a hash like:
    # {
    #   "scientific_name": "Picea abies var. abies",
    #   "rank": "var",
    #   "author": "",
    #   "genus": "Picea",
    #   "status": "accepted",
    #   "confidence": 92
    # }
    def initialize(data, **options)
      @data = data&.deep_symbolize_keys&.compact
      # @data[:scientific_name] = "Mama mia"
      @dry_run = options[:dry_run] || false
      # Explicit source of this ingestion (e.g. 'community' for accepted
      # corrections). Otherwise inferred from the source_* keys of the data.
      @source = options[:source]&.to_s
      @species = ::Species.friendly.find(options[:species_id]) if options[:species_id]

      return unless @data

      check!
      # @TODO perform checks on data here
    end

    def check!
      raise IngesterException, 'No scientific name' if @data[:scientific_name].blank? && @species.nil?
    end

    def ingest!
      return unless @data

      # We get or create the species to change
      @species ||= ::Species.where(scientific_name: @data[:scientific_name]).first
      @species ||= ::Synonym.where(name: @data[:scientific_name]).first&.record

      @species ||= ::Species.new(scientific_name: @data[:scientific_name])

      # If something goes wrong here, we want to go back to the initial state
      # @species.transaction do

      puts "Species for #{@data[:scientific_name]}=#{@species&.scientific_name}"

      override_names!

      # We apply all the data we have on it
      assign_attributes!

      # Source arbitration on trait fields: reject implausible values, keep the
      # column value of a stronger source, and collect provenance facts
      @pending_facts = arbitrate_traits!

      # We update it (or juste return the changes if dry run)
      save_or_return!
      # end
    end

    # When a source sends a name that disagrees with the record it is being
    # ingested into, its nomenclature cannot be trusted for that record: it is
    # describing a different taxon. The name is kept and the nomenclature
    # fields are dropped.
    #
    # Only a *disagreement* triggers this. An ingestion targeted by species_id
    # that simply omits the name is not one — that used to silently wipe
    # author, bibliography and rank on every such call.
    #
    # An accepted correction is the other way round: the disagreement *is* the
    # correction, so the record is renamed (#417).
    def override_names!
      return unless @species
      return if @data[:scientific_name].blank?
      return if @data[:scientific_name] == @species.scientific_name
      return rename! if correction?

      @data[:scientific_name] = @species&.scientific_name
      @data[:genus_name] = @species&.genus_name
      @data[:genus_id] = @species&.genus_id
      @data[:rank] = nil
      @data[:author] = nil
      @data[:bibliography] = nil
    end

    # The sources an accepted RecordCorrection is ingested under.
    CORRECTION_SOURCES = %w[community data].freeze

    def correction?
      CORRECTION_SOURCES.include?(@source)
    end

    # The genus follows the new name, the rank follows its structure unless
    # the correction states one, and the old name becomes a synonym once the
    # save goes through (see #keep_old_name_as_synonym!). A new name whose
    # genus we do not hold is refused rather than filed under the old one.
    def rename!
      new_name = @data[:scientific_name]
      genus_word = new_name.sub(/\A× ?/, '').split(' ').first

      if genus_word != @species.genus&.name
        genus = ::Genus.find_by(name: genus_word)
        raise IngesterException, "Cannot rename to '#{new_name}': no genus named '#{genus_word}'" unless genus

        @data[:genus_id] = genus.id
      end
      @data[:rank] ||= ScientificNameStructureValidator.rank_for(new_name)
      @renamed_from = @species.scientific_name
    end

    # The name a species was known under keeps resolving: by name in the
    # synonymy, by slug through Species.friendly_or_synonym!, and in search
    # through full_token (#361).
    def keep_old_name_as_synonym!
      return unless @renamed_from
      return if ::Synonym.exists?(record_type: 'Species', name: @renamed_from)

      ::Synonym.create!(record: @species, name: @renamed_from)
      @species.save # full_token is rebuilt on save
    rescue ActiveRecord::ActiveRecordError => e
      Rails.logger.warn("[Ingester] Unable to keep '#{@renamed_from}' as a synonym of '#{@species.scientific_name}': #{e.message}")
    end

    def assign_attributes!
      resolve_core_informations!
      resolve_genus!
      resolve_measurements!
      resolve_flags!
      resolve_images!
      resolve_sources!
      resolve_common_names!
      resolve_texts!
      resolve_floats!
      resolve_numbers!
      resolve_bools!
      resolve_enums!
    end

    def save_or_return!
      puts "\nIngesting:".green

      puts @data.to_yaml.green

      puts 'Got: '.green
      puts @species.changes.inspect.green
      puts "\n".green

      return return_hash(@species.changes) if @dry_run

      puts '=========== Before save: ==========='
      puts "  changes: #{@species.changes}"

      # binding.pry
      changes = @species.changes
      a = @species.save

      changes = @species.saved_changes unless @species.saved_changes.empty?

      puts '=========== After save: ==========='
      puts "  saved_changes: #{@species.saved_changes}"

      if a
        persist_facts!
        keep_old_name_as_synonym!
        puts '[Ingester] Ingested !'
      else
        puts "[Ingester] Errors while saving: #{@species.errors.full_messages}"
      end

      return_hash(changes)
    end

    # :image_url,
    # :source_gbif,
    # :source_openfarm,
    # :planting_row_spacing_cm,
    # :planting_spread_cm

    # Will resolve scientific_name, author and cie
    def resolve_core_informations!
      {
        scientific_name: @data[:scientific_name],
        rank: @data[:rank],
        year: @data[:year],
        author: @data[:author]
      }.compact.map {|k, v| @species.send("#{k}=", v) }
    end

    # Will try to match genus or create a new one
    def resolve_genus!
      Converter::Genus.resolve!(@data).each do |k, v|
        @species.send("#{k}=", v)
      end
    end

    # Will convert measurement like fields
    def resolve_measurements!
      Converter::Measurement.resolve!(@data).each do |k, v|
        @species.send("#{k}=", v)
      end
    end

    # Will convert flags like fields
    def resolve_flags!
      Converter::Flag.resolve!(@data).each do |k, v|
        @species.send("#{k}=", v)
      end
    end

    # Will convert images
    def resolve_images!
      Converter::Image.resolve!(@data).each do |k, v|
        @species.send("#{k}=", v)
      end
    end

    # Will convert sources
    def resolve_sources!
      Converter::Source.resolve!(@data).each do |k, v|
        @species.send("#{k}=", v)
      end
    end

    # Will convert common names
    def resolve_common_names!
      Converter::CommonName.resolve!(@data).each do |k, v|
        @species.send("#{k}=", v)
      end
    end

    # Will convert text
    def resolve_texts!
      Converter::Text.resolve!(@data).each do |k, v|
        @species.send("#{k}=", v)
      end
    end

    # Will convert float
    def resolve_floats!
      Converter::Float.resolve!(@data).each do |k, v|
        @species.send("#{k}=", v)
      end
    end

    # Will convert number
    def resolve_numbers!
      Converter::Number.resolve!(@data).each do |k, v|
        @species.send("#{k}=", v)
      end
    end

    # Will convert bool
    def resolve_bools!
      Converter::Boolean.resolve!(@data).each do |k, v|
        @species.send("#{k}=", v)
      end
    end

    # Will convert enum
    def resolve_enums!
      Converter::Enum.resolve!(@data).each do |k, v|
        @species.send("#{k}=", v)
      end
    end

    def return_hash(changes = nil)
      {
        id: @species&.id,
        saved: @species&.persisted?,
        changes: changes || @species&.saved_changes,
        valid: @species&.valid?,
        errors: @species&.errors&.full_messages,
        refused: @refused || {}
      }
    end

    # --- Source arbitration & provenance -----------------------------------

    RESERVED_SOURCE_KEYS = %w[id name type reference url].freeze

    # The source_* keys of the data, as { slug => identifier at that source }.
    # source_powo: 'urn:lsid:...' means POWO, and that is its id over there.
    def source_identifiers
      @source_identifiers ||= @data.keys.map(&:to_s)
        .filter {|k| k.start_with?('source_') }
        .to_h {|k| [k.sub(/\Asource_/, '').sub(/_[a-z]{2}\z/, ''), @data[k.to_sym]] }
        .except(*RESERVED_SOURCE_KEYS)
    end

    # The source of this ingestion: explicit option, else inferred from the
    # source_* keys of the data (strongest one if several), else 'unknown'.
    def detected_source
      return @source if @source.present?

      source_identifiers.keys.min_by {|s| Traits.priority_index(s) } || 'unknown'
    end

    # The id this record carries at the source, so a fact can point back at
    # where its value came from rather than only naming the database.
    def source_record_id_for(source)
      source_identifiers[source]&.to_s
    end

    # For each changed trait field:
    # - implausible value  -> revert the assignment, fact recorded as :rejected
    # - stronger source already claims this attribute and the column is filled
    #   -> revert the assignment (the claim is still recorded as :active)
    # Returns the facts to persist after a successful save.
    def arbitrate_traits!
      source = detected_source
      source_record_id = source_record_id_for(source)
      facts = []
      # { attribute => why the value sent was not assigned }, for the callers
      # that must not report a value as written when it was not.
      @refused = {}

      @species.changes.slice(*Traits.arbitrated_fields).each do |attr, (old_value, new_value)|
        next if new_value.nil?

        # Captured before any revert: what the source actually claimed, in a
        # form a reader can interpret (see #fact_value).
        claimed = fact_value(attr, new_value)

        rejection = rejection_reason(attr, new_value)
        if rejection
          restore_value!(attr, old_value)
          @refused[attr] = rejection
          facts << { attribute_name: attr, source: source, value: claimed,
                     source_record_id: source_record_id,
                     status: :rejected, notes: rejection }
          next
        end

        if Traits.filled?(attr, old_value) && outranked_for?(attr, source)
          puts "[Ingester][Arbitration] keeping #{attr} (another source claims it at least as strongly, '#{source}' recorded as fact only)"
          restore_value!(attr, old_value)
          @refused[attr] = 'a stronger source already gives a value'
        end

        facts << { attribute_name: attr, source: source, value: claimed,
                   source_record_id: source_record_id, status: :active }
      end

      facts
    end

    # Puts the previous value back as `changes` gave it: the raw column value.
    # An ActiveFlag setter takes flag names and reads the stored integer as "no
    # flag", so going through it emptied the colours, months, durations and
    # edible parts it was meant to protect.
    def restore_value!(attr, old_value)
      @species[attr] = old_value
    end

    # Only a *strictly stronger* source may overwrite a filled column. On a tie
    # the existing value stays and the newcomer is recorded as a conflicting
    # fact: two sources of equal authority disagreeing must not be settled by
    # crawl order, which is the silent last-write-wins this system exists to
    # remove. Unknown sources all share the lowest rank, so they tie by default.
    # Re-ingesting the *same* source is not affected (handled by superseding).
    def outranked_for?(attr, source)
      return false unless @species.persisted?

      recorded = @species.species_facts.active_status.for_attribute(attr)
      strongest_other = recorded.reject {|f| f.source == source }
        .min_by {|f| Traits.priority_index(f.source, attr) }

      incumbent_rank = if strongest_other
                         Traits.priority_index(strongest_other.source, attr)
                       elsif recorded.any?
                         # Only this source is on record: it owns the value and
                         # may update it (the previous fact is superseded).
                         return false
                       else
                         # Nothing on record at all: the value predates
                         # provenance recording. It is not unclaimed, just
                         # unattributed, so it gets the configured legacy rank
                         # instead of losing by default.
                         Traits.legacy_value_priority_index(attr)
                       end

      incumbent_rank <= Traits.priority_index(source, attr)
    end

    # Why a value must not be stored, or nil if it may be.
    def rejection_reason(attr, value)
      return "implausible: outside #{Traits.field(attr)['plausible_range']}" unless Traits.plausible?(attr, value)
      return "outside the allowed vocabulary #{Traits.allowed_values(attr).inspect}" unless Traits.allowed_value?(attr, value)

      nil
    end

    # A bitmask column stores an integer that means nothing on its own: a fact
    # recording bloom_months = 28 is unreadable, and the meaning would shift if
    # the flag order ever changed. Record the flag names instead, so the
    # provenance trail stays self-describing.
    def fact_value(attr, raw_value)
      current = @species.send(attr)
      return raw_value unless current.is_a?(ActiveFlag::Value)

      names = current.to_a
      names.any? ? names.join('|') : raw_value
    end

    def persist_facts!
      (@pending_facts || []).each do |fact|
        ::SpeciesFact.record!(species: @species, **fact)
      end
    rescue StandardError => e
      Rails.logger.warn("[Ingester] Unable to record facts for #{@species&.scientific_name}: #{e.message}")
    end

  end
end
