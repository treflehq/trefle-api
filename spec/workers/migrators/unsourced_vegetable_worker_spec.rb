require 'rails_helper'

RSpec.describe Migrators::UnsourcedVegetableWorker do

  it 'journals the run and its report, as a dry run by default' do
    expect { described_class.new.perform }.to change(DataRun, :count).by(1)

    run = DataRun.last
    expect(run.runnable).to eq('Migrators::UnsourcedVegetableWorker')
    expect(run.dry_run).to be(true)
    expect(run.status).to eq('completed')
    expect(run.report.keys).to include('species_emptied', 'plants_emptied', 'edible_false_emptied')
  end

  it 'records a real run as one' do
    described_class.new.perform(false)

    expect(DataRun.last.dry_run).to be(false)
  end

end
