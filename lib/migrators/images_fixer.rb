require 'httparty'

module Migrators
  # Weekly check of every image: puts its URL in its current form, drops the
  # ones gone for good (see ImageUrlCheck) and picks another main image then.
  class ImagesFixer

    def self.run(species_id)
      sp = Species.friendly.find(species_id)
      return if sp.nil?

      return if sp.species_images.count.zero? && sp.main_image_url.nil?

      # One request per URL: the main image is usually one of the images too.
      checks = Hash.new {|known, url| known[url] = ImageUrlCheck.call(url) }

      check_main_image!(sp, checks)
      filter_species_images!(sp, checks)

      if sp.main_image_url.nil?
        candidate = sp.species_images.order(score: :desc)&.reload&.first&.image_url
        sp.main_image_url = uri_for(candidate)
      end
      sp.save
    end

    def self.check_main_image!(sp, checks)
      return if sp.main_image_url.nil?

      url = current_url(sp.main_image_url)
      case checks[url]
      when :ok then sp.main_image_url = url
      when :gone then sp.main_image_url = nil
      end
    end

    def self.filter_species_images!(sp, checks)
      sp.species_images.each do |si|
        url = current_url(si.image_url)
        case checks[url]
        when :ok then si.image_url = url
        when :gone
          Rails.logger.info("[ImagesFixer] species #{sp.id}: dropping image #{si.id}, gone: #{url}")
          si.delete
        end
      end
    end

    def self.current_url(link)
      uri_for(link.gsub('bs.floristic.org', 'bs.plantnet.org'))
    end

    def self.uri_for(link)
      link = link&.gsub(%r{^//}, 'https://')&.gsub('http://', 'https://')&.gsub(' ', '%20')
      return link if link.nil?

      # Some crawled URLs (POWO asset paths in particular) carry unescaped
      # non-ASCII characters (accented author names). URI.parse/HTTParty
      # raise URI::InvalidURIError on those, so percent-encode them here
      # rather than leaving it to the caller.
      URI::DEFAULT_PARSER.escape(link, /[^\x00-\x7F]/)
    end
  end
end
