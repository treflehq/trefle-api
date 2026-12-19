require 'httparty'

module Checks
  class NameAcceptance
    # Exact-name lookups for the species no reference holds locally. Each
    # answer is one of:
    #   { status: :accepted }
    #   { status: :synonym, accepted_name: 'Genus species', reference: url }
    #   { status: :not_accepted, reference: url }   # known, not accepted, no target given
    #   nil                                           # the name is not there
    # A source that cannot be reached raises Unavailable, never answers nil:
    # "could not ask" must not read as "not found".
    module Lookup
      TIMEOUT = 15

      def self.get_json(url, query)
        response = HTTParty.get(url, query: query, timeout: TIMEOUT, headers: { 'User-Agent' => 'Trefle data checks (https://trefle.io)' })
        return nil if response.code == 404
        raise Unavailable, "#{url} answered #{response.code}" unless response.success?

        response.parsed_response
      rescue HTTParty::Error, SocketError, Timeout::Error,
             Errno::ECONNREFUSED, Errno::ECONNRESET, Errno::EHOSTUNREACH, OpenSSL::SSL::SSLError, JSON::ParserError => e
        raise Unavailable, "#{url}: #{e.class} #{e.message}"
      end

      # POWO (Kew). The search is free text: only a result carrying exactly
      # our name counts, never the first accepted hit.
      module Powo
        URL = 'https://powo.science.kew.org/api/2/search'.freeze

        def self.call(name)
          data = Lookup.get_json(URL, { q: name, perPage: 50 })
          results = data.is_a?(Hash) ? Array(data['results']) : []
          hit = results.find {|r| r['name'] == name && r['kingdom'] == 'Plantae' }
          return nil unless hit

          reference = "https://powo.science.kew.org/taxon/#{hit['fqId']}"
          return { status: :accepted, reference: reference } if hit['accepted']

          target = hit['synonymOf']
          if target.is_a?(Hash) && target['name'].present?
            { status: :synonym, accepted_name: target['name'], reference: reference }
          else
            { status: :not_accepted, reference: reference }
          end
        end
      end

      # GBIF backbone, strict exact match.
      module Gbif
        MATCH_URL = 'https://api.gbif.org/v1/species/match'.freeze
        SPECIES_URL = 'https://api.gbif.org/v1/species/'.freeze

        def self.call(name)
          match = Lookup.get_json(MATCH_URL, { name: name, strict: true, kingdom: 'Plantae' })
          return nil unless match.is_a?(Hash) && match['matchType'] == 'EXACT' && match['kingdom'] == 'Plantae'
          return nil unless match['canonicalName'] == name

          reference = "https://www.gbif.org/species/#{match['usageKey']}"
          case match['status']
          when 'ACCEPTED' then { status: :accepted, reference: reference }
          when 'SYNONYM', 'HETEROTYPIC_SYNONYM', 'HOMOTYPIC_SYNONYM', 'PROPARTE_SYNONYM'
            accepted = match['acceptedUsageKey'] && Lookup.get_json("#{SPECIES_URL}#{match['acceptedUsageKey']}", {})
            name = accepted.is_a?(Hash) ? accepted['canonicalName'] : nil
            name.present? ? { status: :synonym, accepted_name: name, reference: reference } : { status: :not_accepted, reference: reference }
          else
            { status: :not_accepted, reference: reference }
          end
        end
      end
    end
  end
end
