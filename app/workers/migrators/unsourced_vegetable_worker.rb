# Empties the vegetable and edible values nothing supports (Migrators::UnsourcedVegetable, #351).
# A long run on a large table: push it to the crawlers queue in production.
#
#   Migrators::UnsourcedVegetableWorker.new.perform          # dry run
#   Migrators::UnsourcedVegetableWorker.new.perform(false)   # for real
class Migrators::UnsourcedVegetableWorker

  include Sidekiq::Worker
  sidekiq_options queue: :migrations, retry: false, backtrace: true

  def perform(dry_run = true) # rubocop:disable Style/OptionalBooleanParameter
    DataRun.track!(runnable: self.class.name, kind: 'migration', dry_run: dry_run) do
      ActiveRecord::Base.uncached { ::Migrators::UnsourcedVegetable.run(dry_run: dry_run).to_h }
    end
  end

end
