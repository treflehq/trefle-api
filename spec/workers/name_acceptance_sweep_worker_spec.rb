require 'rails_helper'

RSpec.describe NameAcceptanceSweepWorker do
  let(:worker) { described_class.new }

  before do
    Sidekiq.redis {|r| r.call('DEL', described_class::CURSOR_KEY) }
    allow(Checks::NameAcceptance).to receive(:run)
  end

  it 'checks the next species no reference holds locally, remotely, and moves the cursor' do
    ids = Checks::NameAcceptance.unlinked_scope.order(:id).limit(2).pluck(:id)

    worker.perform(2, 0)

    ids.each {|id| expect(Checks::NameAcceptance).to have_received(:run).with(id, remote: true) }
    expect(worker.cursor).to eq(ids.last)
  end

  it 'starts over once the pass is complete' do
    total = Checks::NameAcceptance.unlinked_scope.count

    worker.perform(total + 1, 0)

    expect(worker.cursor).to eq(0)
  end
end
