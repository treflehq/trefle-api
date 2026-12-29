require 'rails_helper'

RSpec.describe Migrators::ImagesFixer do
  describe '.uri_for' do
    it 'percent-encodes non-ASCII characters so the URL can be parsed by URI' do
      link = 'https://storage.googleapis.com/powop-assets/neotropikey/' \
             'Raddiella esenbeckii Calderón & Soderstr. - 1.jpg'

      uri = described_class.uri_for(link)

      expect { URI.parse(uri) }.not_to raise_error
      expect(uri).to eq(
        'https://storage.googleapis.com/powop-assets/neotropikey/' \
        'Raddiella%20esenbeckii%20Calder%C3%B3n%20&%20Soderstr.%20-%201.jpg'
      )
    end

    it 'upgrades protocol-relative and http links to https' do
      expect(described_class.uri_for('//example.org/a.jpg')).to eq('https://example.org/a.jpg')
      expect(described_class.uri_for('http://example.org/a.jpg')).to eq('https://example.org/a.jpg')
    end

    it 'returns nil untouched' do
      expect(described_class.uri_for(nil)).to be_nil
    end
  end

  describe '.run' do
    let(:species) { create(:species) }

    it 'normalizes a non-ASCII main_image_url instead of crashing' do
      raw_url = 'https://storage.googleapis.com/powop-assets/neotropikey/Calderón.jpg'
      escaped_url = 'https://storage.googleapis.com/powop-assets/neotropikey/Calder%C3%B3n.jpg'
      species.update_columns(main_image_url: raw_url)
      stub_request(:get, escaped_url).to_return(status: 200)

      expect { described_class.run(species.id) }.not_to raise_error

      expect(species.reload.main_image_url).to eq(escaped_url)
    end

    it 'normalizes a non-ASCII species_image URL instead of crashing' do
      raw_url = 'https://storage.googleapis.com/powop-assets/neotropikey/Calderón.jpg'
      escaped_url = 'https://storage.googleapis.com/powop-assets/neotropikey/Calder%C3%B3n.jpg'
      species.species_images.create!(image_url: raw_url)
      stub_request(:get, escaped_url).to_return(status: 200)

      expect { described_class.run(species.id) }.not_to raise_error

      expect(species.reload.species_images.first.image_url).to eq(escaped_url)
    end

    describe 'an image that does not answer' do
      include ActiveSupport::Testing::TimeHelpers

      let(:url) { "https://images.example.org/#{SecureRandom.hex}.jpg" }
      let!(:image) { species.species_images.create!(image_url: url) }
      let(:first_day) { Time.zone.local(2027, 1, 1) }

      # One weekly run per answer: a status, or an error to raise.
      def weekly_runs(*answers, every: 7.days)
        answers.each_with_index do |answer, i|
          stub = stub_request(:get, url)
          answer.is_a?(Integer) ? stub.to_return(status: answer) : stub.to_raise(answer)
          travel_to(first_day + (i * every)) { described_class.run(species.id) }
        end
      end

      def kept?
        SpeciesImage.exists?(image.id)
      end

      it 'is kept twice, then dropped the third time' do
        weekly_runs(404, 410)
        expect(kept?).to be(true)

        travel_to(first_day + 14.days) { described_class.run(species.id) }
        expect(kept?).to be(false)
      end

      it 'starts again from zero once it answered' do
        weekly_runs(404, 404, 200, 404, 404)

        expect(kept?).to be(true)
      end

      it 'is never dropped for an outage, a refusal or a rate limit' do
        weekly_runs(503, 500, 429, 403, Errno::ECONNREFUSED, SocketError, Net::ReadTimeout, OpenSSL::SSL::SSLError)

        expect(kept?).to be(true)
      end

      it 'does not let an outage clear what was counted' do
        weekly_runs(404, 503, 404, 404)

        expect(kept?).to be(false)
      end

      it 'counts once a day, whatever the number of retries' do
        weekly_runs(404, 404, 404, 404, every: 1.hour)

        expect(kept?).to be(true)
      end

      it 'needs two weeks, not only three failures' do
        weekly_runs(404, 404, 404, every: 3.days)

        expect(kept?).to be(true)
      end

      it 'keeps the main image as long, then takes another image' do
        other = species.species_images.create!(image_url: "https://images.example.org/#{SecureRandom.hex}.jpg")
        stub_request(:get, other.image_url).to_return(status: 200)
        species.update_columns(main_image_url: url)

        weekly_runs(404, 404)
        expect(species.reload.main_image_url).to eq(url)

        travel_to(first_day + 14.days) { described_class.run(species.id) }
        expect(species.reload.main_image_url).to eq(other.image_url)
      end
    end
  end
end
