# Reports species that share a token (Checks::SpeciesDuplicates). Read-only
# on species: it files pending corrections, merges stay manual.
class SpeciesDuplicatesWorker
  include Sidekiq::Worker

  sidekiq_options queue: :checks, retry: false, backtrace: true

  def perform
    found = Checks::SpeciesDuplicates.report_all
    Rails.logger.info("[SpeciesDuplicatesWorker] #{found} pairs sharing a token")
  end
end
