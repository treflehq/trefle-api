module Schemas
  module V1
    module Species # rubocop:todo Metrics/ModuleLength
      def self.base # rubocop:todo Metrics/MethodLength
        {
          id: { type: :integer, description: 'An unique identifier' }, # 101131,
          common_name: { type: :string, nullable: true, description: 'The usual common name, in english, of the species (if any). With the `lang` parameter, its name in that language when it has one.' }, # "grand fir",
          common_name_lang: {
            type: :string, nullable: true,
            description: 'Only with the `lang` parameter: the ISO 639-1 code of the language `common_name` is in, `en` when the species has no name in the requested language, `null` when it has no common name at all.'
          },
          slug: { type: :string, description: 'An unique human-readable identifier (if you can, prefer to use this over id)' }, # "abies-grandis",
          scientific_name: {
            type: :string,
            description: 'The scientific name follows the [Binomial nomenclature](https://en.wikipedia.org/wiki/Binomial_nomenclature), and represents its genus and its species within the genus, resulting in a single worldwide name for each organism. The scientific name of an infraspecific taxons (ranks below species, such as subspecies, forms, varieties...) is a combination of the name of a species and an infraspecific epithet. A connecting term is used to denote the rank. [See IAPT recommendation](https://www.iapt-taxon.org/nomen/pages/main/art_24.html)'
          }, # "Abies grandis",
          year: { type: :integer, nullable: true, description: 'The first publication year of a valid name of this species. [See author citation](https://en.wikipedia.org/wiki/Author_citation_(botany))' }, # 1833,
          bibliography: { type: :string, nullable: true, description: 'The first publication of a valid name of this species. [See author citation](https://en.wikipedia.org/wiki/Author_citation_(botany))' }, # "Penny Cyclop. 1: 30 (1833)",
          author: { type: :string, nullable: true, description: 'The author(s) of the first publication of a valid name of this species. [See author citation](https://en.wikipedia.org/wiki/Author_citation_(botany))' }, # "(Douglas ex D.Don) Lindl.",
          status: { type: :string, enum: %w[accepted unknown], description: 'The acceptance status of this species by IPNI' }, # "Accepted",
          rank: { type: :string, enum: [*::Species.ranks.keys], description: 'The [taxonomic rank](https://en.wikipedia.org/wiki/Taxonomic_rank) of the species' }, # "species",
          family_common_name: { type: :string, nullable: true, description: 'The common name (in english) of the species family' }, # "Pine family",
          family: { type: :string, description: 'The scientific name of the species family' },
          # plant_id: { type: :integer, description: 'The common name (in english) of the species family' }, # 101131,
          genus_id: { type: :integer, description: 'The id of the species genus' }, # 101131,
          genus: { type: :string, description: 'The scientific name of the species genus' },
          image_url: { type: :string, nullable: true, description: 'A main image url of the species' },
          main_image: main_image_schema,
          completion_ratio: { type: :integer, nullable: true, description: 'The percentage (0-100) of trait fields filled for this species. Useful for finding species that would benefit from a contribution.' }, # 62,
          complete_data: { type: :boolean, nullable: true, description: 'Whether this species is considered to have complete data (currently, a completion_ratio above 50%)' }, # true,
          links: Helpers.object_of({
            self: { type: :string, description: 'API endpoint to the species itself' },
            genus: { type: :string, description: 'API endpoint to the species genus' },
            plant: { type: :string, description: 'API endpoint to the species plant' },
            synonyms: { type: :string, description: 'API endpoint to the paginated list of the species synonyms' }
          }, extras: { required: %w[self genus plant synonyms], description: 'API endpoints to related resources' })
        }
      end

      def self.image_properties
        {
          id: { type: :integer, description: 'An unique identifier' }, # 101131,
          image_url: { type: :string, description: 'The url of the image (the original, full size)' },
          thumbnail_url: {
            type: :string, nullable: true,
            description: 'A small version of the image, only where its host serves one: 150x150 px on Pl@ntNet, 400 px on POWO assets. Null otherwise.'
          },
          copyright: { type: :string, nullable: true, description: 'The copyright line of the image, as its source gave it. Don\'t forget to properly credit the author if you\'re using them' },
          licence: {
            type: :string, nullable: true,
            description: 'The licence of the image, read from its copyright: a Creative Commons id (`CC-BY`, `CC-BY-SA`, `CC-BY-NC`, `CC-BY-NC-SA`, no version ' \
                         'when the source gives none), `GPL`, or `LicenseRef-All-Rights-Reserved` (no reuse without the rights holder\'s permission). ' \
                         'Null when the copyright states no licence Trefle can read.'
          },
          licence_url: { type: :string, nullable: true, description: 'A link to the licence text, when there is one' },
          author: { type: :string, nullable: true, description: 'The author of the image to credit, when the source names one' },
          commercial_use_allowed: {
            type: :boolean, nullable: true,
            description: 'Whether the licence allows commercial use (false for NC licences and all rights reserved). Null when the licence is unknown.'
          }
        }
      end

      def self.image_schema(extras:)
        Helpers.array_of(image_properties, extras: extras)
      end

      def self.main_image_schema
        Helpers.object_of(image_properties, extras: {
          nullable: true,
          description: 'The image behind `image_url`, with its licence, author and thumbnail. Null when there is no main image.'
        })
      end

      def self.images_schema
        Helpers.object_of({
          flower: image_schema(extras: { description: 'Image(s) of the species flower' }),
          leaf: image_schema(extras: { description: 'Image(s) of the species leaf' }),
          habit: image_schema(extras: { description: 'Image(s) of the species habit' }),
          fruit: image_schema(extras: { description: 'Image(s) of the species fruit' }),
          bark: image_schema(extras: { description: 'Image(s) of the species bark' }),
          other: image_schema(extras: { description: 'Image(s) of the species other ' }),
          unknown: image_schema(extras: { description: 'Image(s) with no identified part' })
        })
      end

      # What `minimum_root_depth_cm` holds since the TRY import: the column
      # name says minimum, the values are a typical rooting depth.
      ROOT_DEPTH_DESCRIPTION = 'Rooting depth of the species, in centimeters: how deep its roots typically go, ' \
                               'not the soil depth it needs. Values sourced from the TRY plant trait database ' \
                               '(trait "Root rooting depth") are the median of the depths measured for the species; ' \
                               'older values come from USDA PLANTS ("minimum root depth"). The species facts ' \
                               '(`/species/{id}/facts`) name the source of each value. Despite the field name, it is not a minimum.'.freeze

      def self.common_names_schema
        Helpers.object_of(nil, extras: {
          additionalProperties: {
            type: :array,
            items: { type: :string, description: 'A common name of the species in that language' }
          },
          description: 'Common names of the species, grouped by language. Each key is the language code the source ' \
                       'gave: mostly ISO 639-1 two-letter codes (`en`, `fr`, `de`), but older imports used ISO 639-3 ' \
                       'three-letter codes (`eng`, `fra`, `deu`), so one language can appear under both keys and a ' \
                       'client should merge them. A few keys are regional tags (`pt-br`, `zh-tw`, `zh-hant`), and ' \
                       'names with no known language sit under an empty key.'
        })
      end

      def self.distribution_schema
        Helpers.object_of(nil, extras: {
          deprecated: true,
          additionalProperties: {
            type: :array,
            items: { type: :string, description: 'The name of a distribution zone' }
          },
          description: '(Deprecated) Distribution of the species per establishment'
        })
      end

      def self.distribution_item_schema(extras:)
        Helpers.array_of({
          id: { type: :integer, description: 'An unique identifier' }, # 101131,
          name: { type: :string, description: 'The zone name' },
          slug: { type: :string, description: 'An unique, human readable, identifier' },
          tdwg_code: { type: :string, description: 'The TDWG zone unique code' },
          tdwg_level: { type: :integer, description: 'The TDWG zone level' },
          species_count: { type: :integer, description: 'The number of species recorded directly in this zone' },
          species_count_cumulative: { type: :integer, description: 'The number of distinct species recorded in this zone or any zone below it' },
          links: Helpers.object_of({
            self: { type: :string, description: 'API endpoint to the zone itself' },
            species: { type: :string, description: 'API endpoint to the species in this zone' },
            plants: { type: :string, description: 'API endpoint to the plants in this zone' }
          })
        }, extras: extras)
      end

      def self.distributions_schema
        Helpers.object_of({
          native: distribution_item_schema(extras: { description: 'Zones the species is native from' }),
          introduced: distribution_item_schema(extras: { description: 'Zones the species has been introduced' }),
          doubtful: distribution_item_schema(extras: { description: 'Zones the species presence is doubtful' }),
          absent: distribution_item_schema(extras: { description: 'Zones the species is absent and has been wrongly recorded' }),
          extinct: distribution_item_schema(extras: { description: 'Zones the species is extinct' })
        }, extras: {
          description: 'Distribution of the species per establishment'
        })
      end

      def self.light_schema
        Helpers.object_of(
          base.merge({
            synonyms_count: {
              type: :integer,
              description: 'The number of synonyms attached to this record. The names themselves are not embedded in list payloads: ' \
                           'fetch them from `links.synonyms` (which also lists the synonyms attached to the species autonyms).'
            }
          }),
          extras: { required: %w[id rank family genus genus_id scientific_name slug status links synonyms_count], description: 'A species, as listed in collections' }
        )
      end

      # rubocop:todo Metrics/AbcSize
      def self.schema # rubocop:todo Metrics/MethodLength # rubocop:todo Metrics/AbcSize # rubocop:todo Metrics/AbcSize # rubocop:todo Metrics/AbcSize
        Helpers.object_of(
          base.merge({
            duration: {
              type: :array, nullable: true, items: {
                                              type: :string, nullable: true, enum: [*::Species.durations.maps.keys, nil],
                                              description: "The plant duration(s), which can be:\n- Annual: plants that live, reproduce, and die in one growing season.\n- Biennial: plants that need two growing seasons to complete their life cycle, normally completing vegetative growth the first year and flowering the second year.\n- Perennial: plants that live for more than two years, with the shoot system dying back to soil level each year.\n"
                                            },
              description: "The plant duration(s), which can be:\n- Annual: plants that live, reproduce, and die in one growing season.\n- Biennial: plants that need two growing seasons to complete their life cycle, normally completing vegetative growth the first year and flowering the second year.\n- Perennial: plants that live for more than two years, with the shoot system dying back to soil level each year.\n"
            }, # "perrenial",
            edible_part: {
              type: :array, nullable: true, items: {
                                              type: :string, nullable: true, enum: [*::Species.edible_parts.maps.keys, nil],
                                              description: 'The plant edible part(s), if any.'
                                            },
              description: 'The plant edible part(s), if any.'
            }, # "stems",

            edible: { type: :boolean, nullable: true,
                      description: 'Is the species edible? `true` when an edible part is recorded or the species is a ' \
                                   'vegetable; `null` when nothing is known, which is not a "no". `false` is kept for a ' \
                                   'sourced statement that the species is not edible; none is recorded yet.' },
            vegetable: { type: :boolean, nullable: true,
                         description: 'Is the species a vegetable? `null` means unknown; `false` is only served when a ' \
                                      'source says so.' },
            observations: { type: :string, nullable: true, description: 'Some habit observations on the species' },

            images: images_schema,
            common_names: common_names_schema,
            distribution: distribution_schema,
            distributions: distributions_schema,

            flower: Helpers.object_of({
              color: { type: :array, nullable: true, items: { type: :string, nullable: true, enum: [*::Species.flower_colors.maps.keys, nil], description: 'The flower color(s)' }, description: 'The flower color(s)' }, # "Purple",
              conspicuous: { type: :boolean, nullable: true, description: 'Is the flower visible?' }, # true
              sexuality: { type: :string, nullable: true, enum: [*::Species.sexualities.keys, nil], description: 'Sexual system of the flowers (hermaphrodite, monoecious, dioecious...)' },
              inflorescence_type: { type: :string, nullable: true, enum: [*::Species.inflorescence_types.keys, nil], description: 'How the flowers are arranged (raceme, spike, umbel...)' }
            }, extras: { description: 'Flower related fields (the reproductive structure found in flowering plants)' }),

            foliage: Helpers.object_of({
              texture: { type: :string, nullable: true, enum: [*::Species.foliage_textures.keys, nil], description: 'The general texture of the plant’s foliage' }, # "Coarse",
              color: { type: :array, nullable: true, items: { type: :string, nullable: true, enum: [*::Species.foliage_colors.maps.keys, nil], description: 'The leaves color(s)' }, description: 'The leaves color(s)' }, # "Purple",
              leaf_retention: { type: :boolean, nullable: true, description: 'Does the leaves stay all year long?' } # null,
            }, extras: { description: 'Foliage (or leaves) related fields' }),

            fruit_or_seed: Helpers.object_of({
              conspicuous: { type: :boolean, nullable: true, description: 'Is the fruit visible?' }, # null,
              color: { type: :array, nullable: true, items: { type: :string, nullable: true, enum: [*::Species.fruit_colors.maps.keys, nil], description: 'The fruit color(s)' }, description: 'The fruit color(s)' }, # "Purple",
              shape: { type: :string, nullable: true, enum: [*::Species.fruit_shapes.keys, nil], description: 'Fruit type (capsule, berry, drupe...)' }, # null,
              seed_persistence: { type: :boolean, nullable: true, description: 'Are the fruit or seed generally recognized as being persistent on the plant?' } # null
            }, extras: { description: 'Fruit or seed related fields' }),

            specifications: Helpers.object_of({
              # c_n_ratio: { type: :string, nullable: true, description: 'TODO' }, # @TODO "Medium",
              ligneous_type: { type: :string, nullable: true, enum: [*::Species.ligneous_types.keys, nil], description: 'The ligneous type of the woody plant' }, # "species",
              biological_type: { type: :string, nullable: true, enum: [*::Species.biological_types.keys, nil], description: 'Raunkiaer life form (phanerophyte, hemicryptophyte, therophyte...)' },
              growth_form: { type: :string, nullable: true, description: 'The primary growth form on the landscape in relation to soil stabilization on slopes and streamsides? Each plant species is assigned the single growth form that most enhances its ability to stabilize soil' }, # "Stoloniferous",
              growth_habit: { type: :string, nullable: true, description: 'The general appearance, growth form, or architecture of the plant' }, # "Forb/herb",
              growth_rate: { type: :string, nullable: true, description: 'The relative growth speed of the plant' }, # "Rapid",
              # known_allelopath: { type: :boolean, nullable: true, description: 'TODO' }, @TODO # null,
              # lifespan: { type: :string, nullable: true, description: 'TODO' }, # @TODO "Moderate",
              average_height: Helpers.object_of({
                # ft: { type: :integer, nullable: true, description: 'TODO' }, # 1.5,
                cm: { type: :integer, nullable: true, description: 'The average height of the species, in centimeters' } # "TODO"
              }, extras: { description: 'The average height of the species, in centimeters' }),
              maximum_height: Helpers.object_of({
                # ft: { type: :integer, nullable: true, description: 'TODO' }, # null,
                cm: { type: :integer, nullable: true, description: 'The maximum height of the species, in centimeters' } # "TODO"
              }, extras: { description: 'The maximum height of the species, in centimeters' }),
              nitrogen_fixation: {
                type: :string, nullable: true,
                description: 'Capability to fix nitrogen in monoculture (USDA PLANTS scale). In the current data the ' \
                             'value is only `High` or `None`, or null when unknown: the intermediate classes of the ' \
                             'scale (`Low`, `Medium`) are not used, and `None` is a recorded value, not missing data.'
              }, # "None",
              shape_and_orientation: { type: :string, nullable: true, description: 'The predominant shape of the species' }, # "Decumbent",
              toxicity: { type: :string, nullable: true, enum: [*::Species.toxicities.keys, nil], description: 'Relative toxicity of the species for humans or animals' } # "None",
            }, extras: { description: 'Species\'s main characteristics' }),

            growth: Helpers.object_of({
              # anaerobic_tolerance: { type: :string, nullable: true, description: 'TODO' }, @TODO # "None",
              # caco_3_tolerance: { type: :string, nullable: true, description: 'TODO' }, @TODO # "Medium",
              # frost_free_days_minimum: { type: :number, nullable: true, description: 'TODO' },@TODO  # 115,
              days_to_harvest: { type: :number, nullable: true, description: 'The average numbers of days required to from planting to harvest' }, # 8,
              description: { type: :string, nullable: true, description: 'A description on how the plant usually grows' }, # 8,
              sowing: { type: :string, nullable: true, description: 'A description on how to sow the plant' }, # 8,
              ph_maximum: { type: :number, nullable: true, description: 'The maximum acceptable soil pH (of the top 30 centimeters of soil) for the plant' }, # 8,
              ph_minimum: { type: :number, nullable: true, description: 'The minimum acceptable soil pH (of the top 30 centimeters of soil) for the plant' }, # 5.4,
              # minimum_planting_density: Helpers.object_of({
              #   per_acre: { type: :number, nullable: true, description: 'TODO' }, # null,
              #   per_sqm: { type: :number, nullable: true, description: 'TODO' } # "TODO"
              # }),
              light: { type: :integer, nullable: true,
                       description: 'Ecological indicator of light: Ellenberg L class from 1 (deep shade) to 9 (full sun). Describes the habitats where the species grows, not a measurement (see docs.trefle.io/docs/advanced/plants-fields)' },
              atmospheric_humidity: { type: :integer, nullable: true, description: 'Ecological indicator of air humidity: Julve HA class from 1 (very dry air) to 9 (saturated air). Describes the habitats where the species grows, not a measurement' },
              growth_months: { type: :array, nullable: true,
                               items: { type: :string, nullable: true, enum: [*::Species.growth_months.maps.keys, nil], description: 'The most active growth months of the species (usually all year round for perennial plants)' }, description: 'The most active growth months of the species (usually all year round for perennial plants)' },
              bloom_months: { type: :array, nullable: true,
                              items: { type: :string, nullable: true, enum: [*::Species.bloom_months.maps.keys, nil], description: 'The months the species usually blooms' }, description: 'The months the species usually blooms' },
              fruit_months: { type: :array, nullable: true,
                              items: { type: :string, nullable: true, enum: [*::Species.fruit_months.maps.keys, nil], description: 'The months the species usually produces fruits' }, description: 'The months the species usually produces fruits' },

              row_spacing: Helpers.object_of({
                # inches: { type: :number, nullable: true, description: 'TODO' }, # 16,
                cm: { type: :number, nullable: true, description: 'The minimum spacing between each rows of plants, in centimeters' } # "TODO"
              }, extras: { description: 'The minimum spacing between each rows of plants, in centimeters' }),
              spread: Helpers.object_of({
                # inches: { type: :number, nullable: true, description: 'TODO' }, # 16,
                cm: { type: :number, nullable: true, description: 'The average spreading of the plant, in centimeters' } # "TODO"
              }, extras: { description: 'The average spreading of the plant, in centimeters' }),
              minimum_precipitation: Helpers.object_of({
                # inches: { type: :number, nullable: true, description: 'TODO' }, # 16,
                mm: { type: :number, nullable: true, description: 'Minimum precipitation per year, in milimeters per year' } # "TODO"
              }, extras: { description: 'Minimum precipitation per year, in milimeters per year' }),
              maximum_precipitation: Helpers.object_of({
                # inches: { type: :number, nullable: true, description: 'TODO' }, # 55,
                mm: { type: :number, nullable: true, description: 'Maximum precipitation per year, in milimeters per year' } # "TODO"
              }, extras: { description: 'Maximum precipitation per year, in milimeters per year' }),
              minimum_root_depth: Helpers.object_of({
                # inches: { type: :number, nullable: true, description: 'TODO' }, # 10,
                cm: { type: :number, nullable: true, description: ROOT_DEPTH_DESCRIPTION } # "TODO"
              }, extras: { description: ROOT_DEPTH_DESCRIPTION }),
              minimum_temperature: Helpers.object_of({
                deg_f: { type: :number, nullable: true, description: 'The minimum tolerable temperature for the species. In fahrenheit degrees' }, # 10,
                deg_c: { type: :number, nullable: true, description: 'The minimum tolerable temperature for the species. In celsius degrees' } # "TODO"
              }, extras: { description: 'The minimum tolerable temperature for the species. In celsius or fahrenheit degrees' }),
              maximum_temperature: Helpers.object_of({
                deg_f: { type: :number, nullable: true, description: 'The maximum tolerable temperature for the species. In fahrenheit degrees' }, # 10,
                deg_c: { type: :number, nullable: true, description: 'The maximum tolerable temperature for the species. In celsius degrees' } # "TODO"
              }, extras: { description: 'The maximum tolerable temperature for the species. In celsius or fahrenheit degrees' }),
              soil_nutriments: { type: :integer, nullable: true,
                                 description: 'Ecological indicator of soil nutrients: Ellenberg N class from 1 (hyperoligotrophic) to 9 (hypereutrophic). Describes the habitats where the species grows, not a measurement' },
              soil_salinity: { type: :integer, nullable: true, description: 'Ecological indicator of soil salinity: Ellenberg S class from 0 (absent from saline soils) to 9 (hyperhaline). Describes the habitats where the species grows, not a tolerance' },
              soil_texture: { type: :integer, nullable: true, description: 'Required texture of the soil, on a scale from 0 (clay) to 10 (rock)' },
              soil_humidity: { type: :integer, nullable: true, description: 'Ecological indicator of soil humidity: Ellenberg F class from 1 (very dry) to 12 (submerged). Describes the habitats where the species grows, not a measurement' }
              # hardiness_zone: { type: :string, nullable: true, description: 'TODO' }, @TODO
              # adaptation: Helpers.object_of({
              #   medium: { type: :boolean, nullable: true, description: 'TODO' }, # true,
              #   fine: { type: :boolean, nullable: true, description: 'TODO' }, # true,
              #   coarse: { type: :boolean, nullable: true, description: 'TODO' } # true
              # })
            }, extras: { description: 'Growing of farming related fields' }),

            synonyms: {
              type: :array,
              items: Synonym.schema,
              description: "The first #{::SpeciesSerializer::SYNONYMS_LIMIT} synonyms (ordered by name) of the species and of its autonyms " \
                           '(e.g. "Quercus robur subsp. robur", where WCVP attaches the synonyms of the typical subspecies). ' \
                           'The full, paginated list is at `links.synonyms`; `synonyms_count` is the total.'
            },
            synonyms_count: { type: :integer, description: 'The total number of synonyms of the species and of its autonyms (the embedded `synonyms` array is truncated)' },
            hidden_reason: {
              type: :string, nullable: true, enum: [*::Species::HIDDEN_REASONS, nil],
              description: 'Why this record is left out of the lists, the search and the counts while it still resolves by its slug: ' \
                           '`bryophyte` (mosses, liverworts and hornworts, which no reference arbitrates yet), ' \
                           '`fossil` (an extinct taxon). `null` for every listed record.'
            },

            sources: Helpers.array_of({
              id: { type: :string, description: 'An unique identifier from the source' }, # 101131,
              name: { type: :string, description: 'The name of the source' }, # "(Douglas ex D.Don) Lindl.",
              citation: { type: :string, nullable: true, description: 'How to cite the source' }, # "(Douglas ex D.Don) Lindl.",
              url: { type: :string, nullable: true, description: 'The link on the source website, or the publication reference' }, # "(Douglas ex D.Don) Lindl.",
              last_update: { type: :string, description: 'The last time the source was checked' }, # "(Douglas ex D.Don) Lindl.",
              licence: { type: :string, nullable: true, description: 'The SPDX identifier of the licence this source publishes its data under, when known' },
              licence_url: { type: :string, nullable: true, description: 'A link to the full text of the licence' }
            }, extras: { description: 'The symonyms scientific names and authors' })

          }, extras: { description: '' }),
          extras: { required: %w[id scientific_name slug] }
        )
      end

      # rubocop:enable Metrics/AbcSize
    end
  end
end
