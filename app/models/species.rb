# == Schema Information
#
# Table name: species
#
#  id                               :bigint           not null, primary key
#  adapted_to_coarse_textured_soils :boolean
#  adapted_to_fine_textured_soils   :boolean
#  adapted_to_medium_textured_soils :boolean
#  anaerobic_tolerance              :string(255)
#  atmospheric_humidity             :integer
#  author                           :string(255)
#  average_height_cm                :integer
#  bibliography                     :text
#  biological_type                  :integer
#  biological_type_raw              :string
#  bloom_months                     :bigint           default(0), not null
#  c_n_ratio                        :string(255)
#  caco_3_tolerance                 :string(255)
#  checked_at                       :datetime
#  common_name                      :string(255)
#  complete_data                    :boolean
#  completion_ratio                 :integer
#  dissemination                    :integer          default(0), not null
#  dissemination_raw                :string
#  duration                         :bigint           default(0), not null
#  edible                           :boolean
#  edible_part                      :integer          default(0), not null
#  family_common_name               :string(255)
#  family_name                      :string
#  flower_color                     :bigint           default(0), not null
#  flower_conspicuous               :boolean
#  foliage_color                    :bigint           default(0), not null
#  foliage_texture                  :integer
#  frost_free_days_minimum          :float
#  fruit_color                      :bigint           default(0), not null
#  fruit_conspicuous                :boolean
#  fruit_months                     :bigint           default(0), not null
#  fruit_seed_persistence           :boolean
#  fruit_shape                      :integer
#  fruit_shape_raw                  :string
#  full_token                       :text
#  gbif_score                       :integer          default(0), not null
#  genus_name                       :string
#  ground_humidity                  :integer
#  growth_form                      :string(255)
#  growth_habit                     :string(255)
#  growth_months                    :bigint           default(0), not null
#  growth_rate                      :string(255)
#  hardiness_zone                   :integer
#  hidden_reason                    :string
#  images_count                     :integer          default(0), not null
#  inflorescence_form               :integer
#  inflorescence_raw                :string
#  inflorescence_type               :integer
#  inserted_at                      :datetime         not null
#  known_allelopath                 :boolean
#  leaf_retention                   :boolean
#  lifespan                         :string(255)
#  light                            :integer
#  ligneous_type                    :integer
#  main_image_url                   :string
#  maturation_order                 :string
#  maturation_order_raw             :string
#  maximum_height_cm                :integer
#  maximum_precipitation_mm         :integer
#  maximum_temperature_deg_c        :decimal(, )
#  maximum_temperature_deg_f        :decimal(, )
#  minimum_precipitation_mm         :integer
#  minimum_root_depth_cm            :integer
#  minimum_temperature_deg_c        :decimal(, )
#  minimum_temperature_deg_f        :decimal(, )
#  nitrogen_fixation                :string(255)
#  observations                     :text
#  ph_maximum                       :float
#  ph_minimum                       :float
#  phylum                           :string
#  planting_days_to_harvest         :integer
#  planting_description             :text
#  planting_row_spacing_cm          :integer
#  planting_sowing_description      :text
#  planting_spread_cm               :integer
#  pollinisation                    :integer          default(0), not null
#  pollinisation_raw                :string
#  propagated_by                    :bigint           default(0), not null
#  protein_potential                :string(255)
#  rank                             :integer
#  reviewed_at                      :datetime
#  scientific_name                  :string(255)
#  sexuality                        :integer          default(0), not null
#  sexuality_raw                    :string
#  shape_and_orientation            :string(255)
#  slug                             :string(255)
#  soil_nutriments                  :integer
#  soil_salinity                    :integer
#  soil_texture                     :integer
#  sources_count                    :integer          default(0), not null
#  status                           :integer
#  synonyms_count                   :integer          default(0), not null
#  token                            :text
#  toxicity                         :integer
#  vegetable                        :boolean
#  wiki_score                       :integer
#  year                             :integer
#  created_at                       :datetime
#  updated_at                       :datetime         not null
#  genus_id                         :integer
#  main_species_id                  :integer
#  plant_id                         :bigint
#
# Indexes
#
#  index_species_on_author                           (author)
#  index_species_on_average_height_cm                (average_height_cm)
#  index_species_on_common_name                      (common_name)
#  index_species_on_family_common_name               (family_common_name)
#  index_species_on_flower_conspicuous               (flower_conspicuous)
#  index_species_on_genus_name                       (genus_name)
#  index_species_on_light                            (light)
#  index_species_on_main_species_id_and_common_name  (main_species_id,common_name)
#  index_species_on_main_species_id_and_gbif_score   (main_species_id,gbif_score)
#  index_species_on_maximum_height_cm                (maximum_height_cm)
#  index_species_on_minimum_precipitation_mm         (minimum_precipitation_mm)
#  index_species_on_minimum_root_depth_cm            (minimum_root_depth_cm)
#  index_species_on_minimum_temperature_deg_f        (minimum_temperature_deg_f)
#  index_species_on_planting_days_to_harvest         (planting_days_to_harvest)
#  index_species_on_planting_row_spacing_cm          (planting_row_spacing_cm)
#  index_species_on_planting_spread_cm               (planting_spread_cm)
#  index_species_on_slug                             (slug)
#  index_species_on_token                            (token)
#  species_gbif_score_idx                            (gbif_score)
#  species_genus_id_index                            (genus_id)
#  species_main_species_id_index                     (main_species_id)
#  species_plant_id_index                            (plant_id)
#  species_scientific_name_index                     (scientific_name) UNIQUE
#
# Foreign Keys
#
#  species_plant_id_fkey  (plant_id => plants.id)
#
class Species < ApplicationRecord

  extend Pagy::Searchkick
  include ActiveModel::Validations

  COLUMN_TYPES = Species.columns.map {|e| [e.name, e.type] }.to_h

  PLANTS_ATTRIBUTES = %w[
    year bibliography author common_name family_common_name
    genus_id vegetable observations main_image_url reviewed_at
  ].freeze

  STRING_ATTRIBUTES = %I[
    anaerobic_tolerance
    author
    c_n_ratio
    caco_3_tolerance
    common_name
    dissemination
    family_common_name
    growth_form
    growth_habit
    growth_rate
    lifespan
    maturation_order
    nitrogen_fixation
    pollinisation
    protein_potential
    shape_and_orientation
  ].freeze

  belongs_to :plant, optional: true, touch: true
  belongs_to :genus, touch: true
  belongs_to :main_species, class_name: 'Species', optional: true, touch: true
  has_many :species_images, dependent: :destroy
  has_many :foreign_sources_plants, as: :record, dependent: :destroy, inverse_of: :record
  has_many :foreign_sources, through: :foreign_sources_plants
  has_many :record_corrections, as: :record, dependent: :destroy
  has_many :synonyms, as: :record, dependent: :destroy
  has_many :common_names, as: :record, dependent: :destroy

  has_many :species_facts, dependent: :destroy
  has_many :species_trends, dependent: :destroy
  has_many :species_distributions, dependent: :destroy
  has_many :zones, through: :species_distributions

  accepts_nested_attributes_for :common_names
  accepts_nested_attributes_for :species_distributions
  accepts_nested_attributes_for :synonyms
  accepts_nested_attributes_for :foreign_sources_plants
  accepts_nested_attributes_for :species_images

  counter_culture :plant

  # Why a record is kept out of the lists, the search and the site counts
  # while it stays in the database, keeps everything attached to it and
  # resolves by its slug (the detail says why in `hidden_reason`):
  # - bryophyte: mosses, liverworts and hornworts, which no reference
  #   arbitrates yet (WCVP covers vascular plants only; WFO will, once they
  #   are reconciled against it, see TAXONOMY.md "Scope");
  # - fossil: an extinct taxon (GBIF / Paleobiology Database) carrying data,
  #   where an empty one is deleted.
  # Set and cleared by journaled data passes, never by hand. NULL is listed.
  HIDDEN_REASONS = %w[bryophyte fossil].freeze

  validates :hidden_reason, inclusion: { in: HIDDEN_REASONS }, allow_nil: true

  scope :listed, -> { where(hidden_reason: nil) }

  def hidden?
    !hidden_reason.nil?
  end

  # Check the scientific name is well formatted according to rank
  validates :scientific_name,
            scientific_name_length: true,
            scientific_name_structure: true

  enum :rank, {
    species: 0,
    ssp: 1,
    var: 2,
    form: 3,
    hybrid: 4,
    subvar: 5
  }, suffix: true

  enum :status, {
    accepted: 0,
    unknown: 1,
    rejected: 2,
    doubtful: 3
  }, suffix: true

  enum :toxicity, {
    none: 0,
    low: 1,
    medium: 2,
    high: 3
  }, suffix: true

  enum :foliage_texture, {
    fine: 0,
    medium: 1,
    coarse: 2
  }, suffix: true

  enum :ligneous_type, {
    liana: 0,
    subshrub: 1,
    shrub: 2,
    tree: 3,
    parasite: 4
  }, suffix: true

  # Life-form and morphology vocabularies (#385). The labels are the
  # canonical terms the TRY mapping tables already write into facts
  # (trefle-crawlers lib/crawlers/try/mappings/343, 99, 213, 2934), so a
  # sourced fact promotes as-is. Numbering starts at 1 on purpose: sexuality
  # was a NOT NULL DEFAULT 0 column, and a 0 that meant "hermaphrodite" would
  # have turned every undocumented species into one.
  enum :biological_type, {
    phanerophyte: 1,
    megaphanerophyte: 2,
    macrophanerophyte: 3,
    nanophanerophyte: 4,
    hemiphanerophyte: 5,
    pseudophanerophyte: 6,
    chamaephyte: 7,
    hemicryptophyte: 8,
    cryptophyte: 9,
    geophyte: 10,
    helophyte: 11,
    hydrophyte: 12,
    therophyte: 13,
    epiphyte: 14
  }, suffix: true

  enum :fruit_shape, {
    achene: 1,
    berry: 2,
    capsule: 3,
    caryopsis: 4,
    drupe: 5,
    follicle: 6,
    legume: 7,
    mericarp: 8,
    nut: 9,
    pome: 10,
    samara: 11,
    schizocarp: 12,
    silique: 13,
    strobilus: 14,
    syconium: 15,
    utricle: 16
  }, suffix: true

  enum :sexuality, {
    hermaphrodite: 1,
    monoecious: 2,
    dioecious: 3,
    andromonoecious: 4,
    androdioecious: 5,
    gynomonoecious: 6,
    gynodioecious: 7,
    polygamodioecious: 8,
    trioecious: 9,
    trimonoecious: 10
  }, suffix: true

  enum :inflorescence_type, {
    solitary: 1,
    raceme: 2,
    spike: 3,
    head: 4,
    umbel: 5,
    cyme: 6,
    panicle: 7,
    fascicle: 8
  }, suffix: true

  enum :soil_texture, {
    'argile' => 1,
    'intermediaire' => 2,
    'limon' => 3,
    'sable_fin' => 4,
    'sable_grossier' => 5,
    'graviers' => 6,
    'galets' => 7,
    'blocs_fentes_des_parois' => 8,
    'dalle' => 9
  }, suffix: true

  flag :duration, %i[annual biennial perennial]

  # @TODO DEPRECATED / Not used
  flag :propagated_by, %i[bare_root bulbs container corms cuttings seed sod sprigs tubers]
  flag :growth_months,  %i[jan feb mar apr may jun jul aug sep oct nov dec]
  flag :bloom_months,   %i[jan feb mar apr may jun jul aug sep oct nov dec]
  flag :fruit_months,   %i[jan feb mar apr may jun jul aug sep oct nov dec]

  # white -> #ffffff
  # red -> #e6194B
  # brown -> #9A6324
  # orange -> #f58231
  # yellow -> #ffe119
  # lime -> #bfef45
  # green -> #3cb44b
  # cyan -> #42d4f4
  # blue -> #4363d8
  # purple -> #911eb4
  # magenta -> #f032e6
  # grey -> #a9a9a9
  # black -> #000000
  flag :flower_color, %i[white red brown orange yellow lime green cyan blue purple magenta grey black]
  flag :fruit_color, %i[white red brown orange yellow lime green cyan blue purple magenta grey black]
  flag :foliage_color, %i[white red brown orange yellow lime green cyan blue purple magenta grey black]

  flag :edible_part, %i[roots stem leaves flowers fruits seeds tubers]

  before_validation :infer_main_species
  before_validation :infer_rank
  before_validation :infer_genus
  before_validation :complete_cache_fields

  before_create :infer_plant

  before_save :update_completion_ratio!
  # The token is what the uniqueness validation compares, so it has to exist
  # before validation runs. Computed only in before_save, it was still nil on
  # a new record: a near-duplicate ("Aster handelii" beside "Aster ×
  # handelii") passed, was saved with a clashing token, and left both records
  # unsavable. The WCVP import created 20 such pairs on 2026-10-09.
  before_validation { self.token = computed_token }
  before_save :regenerate_tokens!

  extend FriendlyId
  friendly_id :scientific_name, use: :slugged

  # Connecting terms an autonym can carry (the infraspecific ranks of
  # `enum :rank` that repeat the species epithet: ssp, var, form, subvar).
  AUTONYM_TERMS = %w[subsp. var. f. subvar.].freeze

  # The names of this species' autonyms: the infraspecific records that
  # repeat the species epithet ("Quercus robur subsp. robur"). WCVP attaches
  # the synonyms of the typical subspecies/variety to that autonym rather
  # than to the species, so a reader of "Quercus robur" would otherwise never
  # see them (5 synonyms on the species, 333 on its autonym). Derived from
  # the name rather than from `main_species_id` because a few thousand
  # autonyms are not linked to their species through that column.
  def autonym_names
    return [] unless species_rank?

    genus_part, epithet, *rest = scientific_name.to_s.split
    return [] if epithet.blank? || rest.any?

    AUTONYM_TERMS.map {|term| "#{genus_part} #{epithet} #{term} #{epithet}" }
  end

  # The synonyms attached to this species and to its autonyms, in one query:
  # the join on `species` adds `attached_to_name` (the scientific name of the
  # record each synonym hangs on) to every row, so the serializer can say
  # which one it came from. Unordered; callers add their own order.
  def synonyms_with_autonyms
    Synonym.joins('INNER JOIN species ON species.id = synonyms.record_id')
      .where(synonyms: { record_type: 'Species' })
      .where('species.id = :id OR species.scientific_name IN (:names)', id: id, names: autonym_names)
      .select('synonyms.*, species.scientific_name AS attached_to_name')
  end

  def synonyms_with_autonyms_count
    @synonyms_with_autonyms_count ||= synonyms_with_autonyms.count(:all)
  end

  # Resolves a slug or id, falling back on the synonymy: a species merged
  # into its accepted taxon keeps answering through the Synonym that
  # replaced it, so stored slugs survive the merge.
  def self.friendly_or_synonym!(param)
    friendly.find(param)
  rescue ActiveRecord::RecordNotFound
    synonym = Synonym.find_by(record_type: 'Species', slug: param.to_s)
    raise unless synonym&.record.is_a?(Species)

    synonym.record
  end

  # For a record whose name is not accepted: the species that lists this name
  # among its synonyms, i.e. the accepted name to point readers to. Nil for an
  # accepted name, and for a name no accepted record claims yet.
  def accepted_name
    return nil if status.nil? || accepted_status?

    Synonym.where(record_type: 'Species').where('lower(name) = ?', scientific_name.to_s.downcase).first&.record
  end

  after_save :setup_main_species

  auto_strip_attributes(*STRING_ATTRIBUTES, squish: true)

  validates :scientific_name, uniqueness: true
  # rubocop:todo Style/FormatStringToken
  validates :token, uniqueness: { allow_nil: true, message: 'A species with a close scientific name is already registered (token=%{value})' }
  # rubocop:enable Style/FormatStringToken

  include Filterable
  include Sortable
  include Rangeable

  include Scopes::Species

  # Elasticsearch search
  include Search::Species

  # Will worward his data to the plant
  def setup_main_species
    return unless main_species.nil? || main_species.id == id

    attrs = merge_plant_over_species.merge(main_species_gbif_score: gbif_score)
    # A root species claims an unclaimed plant: no creation path used to set
    # this, which left 52,601 plants without a main species (#404).
    attrs[:main_species_id] = id if plant.main_species_id.nil? && !::Plant.exists?(main_species_id: id)
    plant.update_columns(attrs)
  end

  def complete_cache_fields
    self.genus_name = genus&.name
    self.common_name = common_name&.capitalize if common_name
    self.family_name = genus&.family&.name
    self.family_common_name = genus&.family&.common_name
    # A cache of #edibility for ordering and the admin; filter, search and
    # payload read the definition itself, so a write that skips this callback
    # cannot make them disagree (#351).
    self.edible = edibility

    self.minimum_temperature_deg_c = Temperature.from_fahrenheit(minimum_temperature_deg_f).celsius&.to_i if minimum_temperature_deg_f

    self.minimum_temperature_deg_f = Temperature.from_celsius(minimum_temperature_deg_c).fahrenheit&.to_i if minimum_temperature_deg_c

    self.maximum_temperature_deg_c = Temperature.from_fahrenheit(maximum_temperature_deg_f).celsius&.to_i if maximum_temperature_deg_f
    self.maximum_temperature_deg_f = Temperature.from_celsius(maximum_temperature_deg_c).fahrenheit&.to_i if maximum_temperature_deg_c

    return unless main_image_url.nil?

    candidate = species_images.order(score: :desc).where(part: :habit)&.first&.image_url
    candidate ||= species_images.order(score: :desc)&.first&.image_url
    self.main_image_url = candidate if candidate
  end

  # Percentage of filled trait fields, as defined by config/traits.yml:
  # - only trait categories count (no cache/identity/USDA-legacy columns)
  # - a field only counts when applicable (e.g. planting_* for edibles)
  # - false is a filled value; 0 is only "empty" for bitmask/enum fields
  def current_completion_percentage
    fields = Traits.completion_fields.select {|f| Traits.applicable?(f, self) }
    return 0 if fields.empty?

    complete = fields.count {|f| Traits.filled?(f, attributes[f]) }

    Rails.logger.debug("[current_completion_percentage] #{complete} complete fields over #{fields.length} fields")
    ((complete.to_f / fields.length) * 100).to_i
  end

  # Edibility has one definition (#351): true when a part is recorded as
  # edible or the species is a vegetable, nil when nothing says either way.
  # false is reserved for a sourced negative, a fact saying "not edible",
  # which no source asserts yet: absence of evidence is not served as false.
  # EDIBLE_SQL is the same test for the filters.
  EDIBLE_SQL = '(species.edible_part <> 0 OR species.vegetable IS TRUE)'.freeze

  def edibility
    true if edible_part&.any? || vegetable
  end

  # Unknown edibility is NULL since #351: order[edible]=desc keeps the edible
  # species first, as it did when the unknowns were false.
  def self.nulls_last_sort_fields
    %w[edible]
  end

  def update_completion_ratio!
    self.completion_ratio = current_completion_percentage
    self.complete_data = (completion_ratio > 50)
  end

  # Theses are tokens used for integrity and search
  def regenerate_tokens!
    # This one is for integrity, to avoir same species with similar names
    self.token = computed_token

    # We tokenize the english common names (Ex: Strawberry)
    names_tokens = common_names
      .where(lang: 'en')
      .pluck(:name)
      .map {|e| e.parameterize.split('-') }
      .flatten
      .uniq

    # We tokenize the synonyms
    syn_tokens = synonyms
      .pluck(:name)
      .map {|e| e.parameterize.split('-') }
      .flatten
      .uniq

    # This one is for search, with the known common names & synonyms
    self.full_token = [
      token,
      *names_tokens,
      *syn_tokens
    ].join(' ').strip
  end

  def computed_token
    ::Utils::ScientificName.tokenize(scientific_name)
  end

  def infer_genus
    return if genus_id

    self.genus_id ||= main_species.genus_id if main_species
    self.genus_id ||= Genus.find_by_name(scientific_name.split(' ').first)&.id
  end

  def infer_plant
    return if plant_id

    self.plant_id ||= main_species.plant_id if main_species

    return if plant_id

    return unless genus

    self.plant_id = Plant.where(scientific_name: root_name, genus: genus).first_or_create!(
      attributes.slice(*PLANTS_ATTRIBUTES).compact
    )&.id
  end

  # @TODO Not sure, we disable that for now
  def inherit_from_plant
    return unless plant

    assign_attributes(merge_species_over_plant)
  end

  def inherit_complete_data_from_species(from)
    assign_attributes(merge_from_complete_data(from))
    save
  end

  def infer_main_species
    self.main_species_id = nil if has_root_name? && species_rank?
  end

  def infer_rank
    return unless rank.nil?

    self.rank = 'species' if main_species_id.nil? && has_root_name?
  end

  def merge_plant_over_species
    merge_attrs = PLANTS_ATTRIBUTES

    pattrs = plant&.reload ? plant.reload.attributes.slice(*merge_attrs).compact : {}
    attributes.slice(*merge_attrs).compact.merge(pattrs)
  end

  def merge_species_over_plant
    merge_attrs = PLANTS_ATTRIBUTES
    pattrs = plant&.reload ? plant.reload.attributes.slice(*merge_attrs).compact : {}
    pattrs.merge(attributes.slice(*merge_attrs).compact)
  end

  def merge_from_complete_data(species_from)
    merge_attrs = merge_attributes_keys

    theirs = species_from ? species_from.attributes.slice(*merge_attrs).compact : {}
    ours = attributes.slice(*merge_attrs).compact
    theirs.merge(ours)
  end

  def has_root_name?
    root_name == scientific_name
  end

  def root_name
    Species.root_scientific_name(scientific_name)
  end

  def merge_attributes
    zero_based_attrs = %w[
      bloom_months
      dissemination
      duration
      edible_part
      flower_color
      foliage_color
      fruit_color
      fruit_months
      gbif_score
      growth_months
      images_count
      pollinisation
      propagated_by
      sources_count
      synonyms_count
    ]
    attributes
      .slice(*merge_attributes_keys)
      .reject {|k, v| zero_based_attrs.include?(k) && v.zero? }
      .compact
  end

  def merge_attributes_keys
    attributes.keys.without(
      # We want all species fields, without theses ones
      %w[
        id slug inserted_at updated_at plant_id scientific_name rank
        checked_at main_species_id token full_token created_at reviewed_at complete_data
        sources_count images_count synonyms_count gbif_score
      ]
    )
  end

  def self.root_scientific_name(full)
    full.gsub(/\s+(var|ssp|subvar|(fo?)|subsp)\.\s+.*/, '')
  end

  def minimum_planting_density_in(unit)
    return nil unless minimum_planting_density

    (minimum_planting_density_value / Measured::Area.new(1, minimum_planting_density_unit).convert_to(unit).value).to_f
  end
end
