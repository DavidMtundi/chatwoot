require 'rails_helper'

RSpec.describe Workflows::ExecuteRunJob do
  let(:account) { create(:account) }
  let(:conversation) { create(:conversation, account: account) }
  let(:message) do
    create(:message, account: account, conversation: conversation, message_type: :incoming, content: 'How much are the hostel fees per term?')
  end
  let(:workflow) { create(:workflow, account: account, definition: { start: steps.first[:id], steps: steps }) }
  let(:run) { create(:workflow_run, workflow: workflow, conversation: conversation, message: message) }
  let(:endpoint) { 'https://api.openai.com/v1/chat/completions' }
  let(:notes) { conversation.messages.where(private: true) }

  before do
    stub_request(:get, 'https://api.openai.com/v1/models').to_return(status: 200)
    create(:integrations_hook, :openai, account: account)
  end

  def stub_ai(answer)
    body = {
      id: 'chat-1', object: 'chat.completion', model: 'gpt-6-luna',
      choices: [{ index: 0, finish_reason: 'stop', message: { role: 'assistant', content: answer.to_json } }],
      usage: { prompt_tokens: 10, completion_tokens: 5, total_tokens: 15 }
    }
    stub_request(:post, endpoint).to_return(status: 200, body: body.to_json, headers: { 'Content-Type' => 'application/json' })
  end

  def outcomes
    run.reload.log.map { |entry| [entry['step_id'], entry['outcome']] }
  end

  context 'with a sorting step' do
    let(:steps) do
      [
        { id: 'sort', type: 'ai_sort', yes: 'note', no: 'urgent',
          categories: [{ name: 'admissions', value: 'Joining the school' }, { name: 'fees', value: 'Prices and payments' }] },
        { id: 'note', type: 'action', action_name: 'add_private_note', action_params: ['Sorted'] },
        { id: 'urgent', type: 'action', action_name: 'change_priority', action_params: ['urgent'] }
      ]
    end

    it 'adds the label of the chosen category' do
      stub_ai({ category: 2 })

      described_class.perform_now(run)

      expect(outcomes).to eq([%w[sort yes], %w[note done]])
      expect(run.log.first['category']).to eq('fees')
      expect(conversation.reload.label_list).to eq(['fees'])
      expect(WebMock).to(have_requested(:post, endpoint).with { |request| request.body.include?('2. fees: Prices and payments') })
    end

    it 'follows No without a label when nothing fits or the number is not in the list' do
      [0, 9].each do |number|
        stub_ai({ category: number })
        other_run = create(:workflow_run, workflow: workflow, conversation: conversation, message: message)
        described_class.perform_now(other_run)

        expect(other_run.reload.log.pluck('outcome')).to eq(%w[no done])
      end
      expect(conversation.reload.label_list).to be_empty
    end

    it 'stops and hands over when the provider refuses the request' do
      stub_request(:post, endpoint).to_return(status: 401, body: { error: { message: 'Bad key' } }.to_json,
                                              headers: { 'Content-Type' => 'application/json' })

      described_class.perform_now(run)

      expect(run.reload).to be_failed
      expect(run.log.last).to include('outcome' => 'failed', 'error' => a_string_including('Bad key'))
      expect(notes.count).to eq(1)
    end

    it 'stops when OpenAI is not connected' do
      account.hooks.destroy_all

      described_class.perform_now(run)

      expect(run.reload.log.last['error']).to include('OpenAI is not connected')
    end
  end

  context 'with a draft step' do
    let(:steps) { [{ id: 'draft', type: 'ai_draft', guidance: 'Sign off as Admissions' }] }

    before { create(:knowledge_answer, account: account, question: 'What are the hostel fees?', answer: 'Hostel fees are 12,000 per term.') }

    it 'leaves the draft as a private note and sends nothing' do
      stub_ai({ answered: true, reply: 'It is 12,000 per term, {{contact.email}}.', sources: [1] })

      described_class.perform_now(run)

      note = notes.last
      expect(outcomes).to eq([%w[draft yes]])
      expect(note.content).to include('Draft reply written by AI', 'It is 12,000 per term, { {contact.email}}.', 'What are the hostel fees?')
      expect(note.content_attributes['ai_draft']).to eq('It is 12,000 per term, { {contact.email}}.')
      expect(conversation.messages.outgoing.where(private: false)).to be_empty
    end

    it 'gives the AI the knowledge and the conversation, but not private notes' do
      create(:message, account: account, conversation: conversation, message_type: :outgoing, private: true, content: 'Secret discount')
      stub_ai({ answered: false, reply: '', sources: [] })

      described_class.perform_now(run)

      expect(outcomes).to eq([%w[draft no]])
      expect(WebMock).to(have_requested(:post, endpoint).with do |request|
        request.body.include?('12,000 per term') && request.body.include?('Sign off as Admissions') && request.body.exclude?('Secret discount')
      end)
    end

    it 'does not ask the AI when no knowledge is related' do
      message.update!(content: 'Can I bring my dog?')

      described_class.perform_now(run)

      expect(outcomes).to eq([%w[draft no]])
      expect(WebMock).not_to have_requested(:post, endpoint)
    end

    context 'when the email comes from a no-reply address' do
      let(:conversation) do
        contact = create(:contact, account: account, email: 'no-reply@example.com')
        create(:conversation, account: account, inbox: create(:channel_email, account: account).inbox, contact: contact)
      end

      it 'does not ask the AI for a draft' do
        described_class.perform_now(run)

        expect(outcomes).to eq([%w[draft no]])
        expect(WebMock).not_to have_requested(:post, endpoint)
      end
    end
  end

  describe 'testing a workflow' do
    let(:steps) { [{ id: 'sort', type: 'ai_sort', categories: [{ name: 'fees' }], yes: 'draft' }, { id: 'draft', type: 'ai_draft' }] }
    let(:test_log) { Workflows::TestService.new(workflow: workflow, conversation: conversation).perform }

    before do
      message
      create(:knowledge_answer, account: account, question: 'What are the hostel fees?', answer: 'Hostel fees are 12,000 per term.')
    end

    it 'shows what the AI chose and wrote without changing the conversation' do
      stub_ai({ category: 1, answered: true, reply: 'It is 12,000.', sources: [1] })

      expect(test_log).to match([a_hash_including(outcome: 'yes', category: 'fees'), a_hash_including(outcome: 'yes', draft: 'It is 12,000.')])
      expect(conversation.reload.label_list).to be_empty
      expect(notes).to be_empty
    end

    it 'shows a problem with the AI and stops there' do
      stub_request(:post, endpoint).to_timeout

      expect(test_log).to match([a_hash_including(step_id: 'sort', outcome: 'failed', error: a_string_including('AI'))])
    end
  end
end
