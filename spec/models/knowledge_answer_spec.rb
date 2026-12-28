require 'rails_helper'

RSpec.describe KnowledgeAnswer do
  let(:answer) { create(:knowledge_answer, question: 'What are the fees?', variations: [' How much is it? ', '', 'How much is it?']) }

  it 'keeps one searchable passage for every way of asking' do
    expect(answer.passages.pluck(:phrase)).to contain_exactly('What are the fees?', 'How much is it?')

    answer.update!(variations: [], answer: '500')
    expect(answer.passages.reload.pluck(:phrase, :content)).to eq([['What are the fees?', '500']])

    answer.destroy!
    expect(KnowledgePassage.count).to eq(0)
  end

  it 'rejects a repeated question, long variations and too many of them' do
    copy = build(:knowledge_answer, account: answer.account, question: 'What are the fees?')
    expect(copy).not_to be_valid
    expect(build(:knowledge_answer, variations: ['a' * 256])).not_to be_valid
    expect(build(:knowledge_answer, variations: Array.new(21, &:to_s))).not_to be_valid
  end
end
