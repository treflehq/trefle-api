# Asks POWO, then GBIF, whether the names no reference holds locally are
# accepted (Checks::NameAcceptance, remote). Walks those species by id from
# a cursor kept in Redis, BATCH_SIZE per run, one species every PAUSE
# seconds: at 200 an hour, the ~27,700 species unlinked on 2026-11-02 make a
# full pass in about six days, then the cursor starts over.
#
# Each species costs one to three requests, so the load on POWO and GBIF
# stays under one request a second. A source out of reach leaves the
# species unchecked; it is asked again on the next pass.
class NameAcceptanceSweepWorker
  include Sidekiq::Worker

  sidekiq_options queue: :checks, retry: false, backtrace: true

  BATCH_SIZE = 200
  PAUSE = 2 # seconds between two species
  CURSOR_KEY = 'checks:name_acceptance:cursor'.freeze

  def perform(batch_size = BATCH_SIZE, pause = PAUSE)
    ids = next_ids(batch_size)
    ids.each_with_index do |id, i|
      sleep(pause) if i.positive? && pause.positive?
      Checks::NameAcceptance.run(id, remote: true)
    end
    self.cursor = ids.size < batch_size ? 0 : ids.last
    Rails.logger.info("[NameAcceptanceSweepWorker] checked #{ids.size}, cursor #{cursor}")
  end

  def cursor
    Sidekiq.redis {|r| r.call('GET', CURSOR_KEY) }.to_i
  end

  private

  def cursor=(value)
    Sidekiq.redis {|r| r.call('SET', CURSOR_KEY, value.to_s) }
  end

  def next_ids(batch_size)
    Checks::NameAcceptance.unlinked_scope.where('species.id > ?', cursor).order(:id).limit(batch_size).pluck(:id)
  end
end
