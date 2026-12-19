require 'rails_helper'

RSpec.describe SpeciesDuplicatesWorker do
  it 'reports the pairs sharing a token' do
    a, b = Species.limit(2).to_a
    b.update_columns(token: a.token)

    expect { described_class.new.perform }.to change { RecordCorrection.where(warning_type: 'Checks::SpeciesDuplicates').count }.by(1)
  end
end
