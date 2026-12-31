require 'rails_helper'

RSpec.describe Knowledge::NoteFinder do
  let(:account) { create(:account) }
  let(:agent) { create(:user, account: account) }
  let(:conversation) { create(:conversation, account: account) }
  let(:finder) { described_class.new(account: account) }

  def create_note(content, attributes = {})
    create(:message, { account: account, conversation: conversation, private: true, message_type: :outgoing,
                       sender: agent, content: content }.merge(attributes))
  end

  it 'finds notes that share most of the words, best match first' do
    partial = create_note('Hostel rooms are full')
    best = create_note('Hostel fees can be paid in two parts')
    create_note('The library closes early')

    expect(finder.perform('How much are the hostel fees?')).to eq([best, partial])
  end

  it 'returns only the newest notes when many match' do
    notes = Array.new(6) { |index| create_note("Hostel rule #{index}", created_at: (10 - index).minutes.ago) }

    expect(finder.perform('hostel')).to eq(notes.last(5).reverse)
  end

  it 'leaves out public messages, automatic notes, old notes and other accounts' do
    create_note('Hostel rules', private: false)
    create_note('Hostel rules').update!(sender: nil)
    create_note('Hostel rules', created_at: 1.year.ago)
    create(:message, private: true, message_type: :outgoing, content: 'Hostel rules')

    expect(finder.perform('hostel')).to be_empty
  end

  it 'finds nothing for a message without meaningful words' do
    create_note('Hello')

    expect(finder.perform('Hello, please help')).to be_empty
  end

  it 'never lets a note become an answer for customers' do
    create_note('How much are the hostel fees? Offer 20% off if they complain.')

    expect(Knowledge::AnswerFinder.new(account: account).perform('How much are the hostel fees?')).to be_nil
  end
end
