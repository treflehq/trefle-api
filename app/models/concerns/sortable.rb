module Sortable
  extend ActiveSupport::Concern

  module ClassMethods
    def sort_with(filtering_params)
      results = where(nil)
      filtering_params_hash = filtering_params.is_a?(Hash) ? filtering_params : filtering_params.to_unsafe_hash
      sort_hash = filtering_params_hash.map do |key, value|
        dir = value.to_s.underscore.strip == 'desc' ? :desc : :asc
        [key&.to_s&.strip&.downcase&.to_sym, dir]
      end.to_h
      results.order(*sort_hash.map {|key, dir| sort_node(key, dir) }, id: :asc)
    end

    # Columns where NULL means "unknown" and must not lead a descending sort,
    # which Postgres would otherwise do (NULLS FIRST is its DESC default).
    def nulls_last_sort_fields
      []
    end

    private

    def sort_node(key, dir)
      return { key => dir } unless dir == :desc && nulls_last_sort_fields.include?(key.to_s)

      arel_table[key].desc.nulls_last
    end
  end
end
