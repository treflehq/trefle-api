module Migrators
  # Whether an image URL still answers, and whether one that does not has been
  # gone long enough to be dropped.
  #
  # ImagesFixer used to delete an image on the first answer that was not a 2xx:
  # an outage at the host, on the day of the weekly run, lost all its images.
  # Now only a 404 or a 410 says "gone". A 429, a 5xx, a refusal (401, 403), a
  # timeout or any network error, ours included, says nothing about the image:
  # it neither counts nor clears what was counted.
  #
  # An image is dropped once it was found gone on MIN_DAYS different days that
  # span at least MIN_SPAN, with no success in between. The days live in a Redis
  # set, so a retried job or a URL shared by several species counts once a day,
  # and losing Redis only postpones a deletion.
  class ImageUrlCheck

    GONE_CODES = [404, 410].freeze
    MIN_DAYS = 3
    MIN_SPAN = 14.days
    # Outlives the gap between two runs, then forgets the URLs nobody checks.
    MEMORY = 60.days
    TIMEOUT = 20

    NETWORK_ERRORS = [
      HTTParty::Error, SocketError, SystemCallError, Timeout::Error, EOFError, IOError,
      OpenSSL::SSL::SSLError, Net::HTTPBadResponse, Net::ProtocolError, Zlib::Error, URI::InvalidURIError
    ].freeze

    # :ok, :gone (to drop) or :unsure (to keep as it is).
    def self.call(url)
      response = HTTParty.get(url, timeout: TIMEOUT)
      return forget(url) && :ok if response.ok?
      return :unsure unless GONE_CODES.include?(response.code)

      confirmed?(record_gone(url)) ? :gone : :unsure
    rescue *NETWORK_ERRORS => e
      Rails.logger.info("[ImageUrlCheck] #{url} not checked: #{e.class}")
      :unsure
    end

    def self.confirmed?(days)
      days.size >= MIN_DAYS && days.max - days.min >= MIN_SPAN.in_days
    end

    # Records today and returns every day the URL was found gone.
    def self.record_gone(url)
      Sidekiq.redis do |r|
        r.call('SADD', key(url), Date.current.iso8601)
        r.call('EXPIRE', key(url), MEMORY.to_i)
        r.call('SMEMBERS', key(url)).map {|day| Date.iso8601(day) }
      end
    end

    def self.forget(url)
      Sidekiq.redis {|r| r.call('DEL', key(url)) }
      true
    end

    def self.key(url)
      "image_url_check:gone:#{Digest::SHA256.hexdigest(url)}"
    end

    private_class_method :confirmed?, :record_gone, :forget, :key

  end
end
