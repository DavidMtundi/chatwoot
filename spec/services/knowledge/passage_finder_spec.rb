require 'rails_helper'

RSpec.describe Knowledge::PassageFinder do
  let(:account) { create(:account) }

  before do
    create(:knowledge_answer, account: account, question: 'What are the hostel fees?', variations: ['How much is the hostel?'],
                              answer: 'Hostel fees are 12,000 per term.')
    create(:knowledge_answer, account: account, question: 'When is the library open?', answer: 'Every weekday from 8am.')
    create(:knowledge_answer, question: 'What are the hostel fees?', answer: 'Another business')
  end

  it "finds the account's related knowledge once, however it is worded" do
    expect(described_class.new(account).perform('Please tell me the price of a hostel').map(&:content)).to eq(['Hostel fees are 12,000 per term.'])
  end

  it 'finds nothing for unrelated or empty text' do
    expect(described_class.new(account).perform('Can I bring my dog?')).to be_empty
    expect(described_class.new(account).perform('  ')).to be_empty
  end
end
