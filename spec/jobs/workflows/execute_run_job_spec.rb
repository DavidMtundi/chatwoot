require 'rails_helper'

RSpec.describe Workflows::ExecuteRunJob do
  let(:account) { create(:account) }
  let(:inbox) { create(:inbox, account: account) }
  let(:conversation) { create(:conversation, account: account, inbox: inbox) }
  let(:message) { create(:message, account: account, conversation: conversation, message_type: :incoming, content: 'What are the fees?') }
  let(:steps) do
    [
      { id: 'check', type: 'condition', yes: 'label', no: 'resolve',
        conditions: [{ attribute_key: 'content', filter_operator: 'contains', values: ['fees'], query_operator: nil }] },
      { id: 'label', type: 'action', action_name: 'add_label', action_params: ['fees'], next: 'reply' },
      { id: 'reply', type: 'action', action_name: 'send_message', action_params: ['We will reply soon'] },
      { id: 'resolve', type: 'action', action_name: 'resolve_conversation' }
    ]
  end
  let(:workflow) { create(:workflow, account: account, definition: { start: steps.first[:id], steps: steps }) }
  let(:run) { create(:workflow_run, workflow: workflow, conversation: conversation, message: message) }

  def outcomes
    run.reload.log.map { |entry| [entry['step_id'], entry['outcome']] }
  end

  it 'follows the Yes branch and records every step' do
    described_class.perform_now(run)

    expect(run.reload).to be_completed
    expect(outcomes).to eq([%w[check yes], %w[label done], %w[reply done]])
    expect(conversation.reload.label_list).to eq(['fees'])
    expect(conversation.messages.outgoing.last).to have_attributes(content: 'We will reply soon', sender: nil)
    expect(conversation).to be_open
  end

  it 'follows the No branch' do
    message.update!(content: 'Hello')

    described_class.perform_now(run)

    expect(outcomes).to eq([%w[check no], %w[resolve done]])
    expect(conversation.reload).to be_resolved
  end

  it 'does not message no-reply senders but still runs the other steps' do
    conversation.update!(inbox: create(:channel_email, account: account).inbox)
    conversation.contact.update!(email: 'no-reply@example.com')

    described_class.perform_now(run)

    expect(outcomes).to eq([%w[check yes], %w[label done], %w[reply not_sent]])
    expect(conversation.reload.label_list).to eq(['fees'])
    expect(conversation.messages.outgoing).to be_empty
  end

  it 'does not run the same run twice' do
    2.times { described_class.perform_now(run) }

    expect(conversation.messages.outgoing.count).to eq(1)
  end

  context 'with a wait followed by a reply check' do
    let(:agent) { create(:user, account: account) }
    let(:steps) do
      [
        { id: 'wait', type: 'wait', minutes: 60, next: 'replied' },
        { id: 'replied', type: 'replied', by: 'agent', no: 'urgent' },
        { id: 'urgent', type: 'action', action_name: 'change_priority', action_params: ['urgent'] }
      ]
    end

    it 'waits, then acts when nobody replied' do
      freeze_time
      expect { described_class.perform_now(run) }.to have_enqueued_job(described_class).with(run).at(60.minutes.from_now)
      expect(run.reload).to be_waiting

      described_class.perform_now(run)
      expect(conversation.reload.priority).to be_nil

      travel 61.minutes
      described_class.perform_now(run)
      expect(run.reload).to be_completed
      expect(conversation.reload.priority).to eq('urgent')
    end

    it 'takes the Yes path when an agent replied during the wait' do
      described_class.perform_now(run)
      create(:message, account: account, conversation: conversation, message_type: :outgoing, sender: agent)

      travel 61.minutes
      described_class.perform_now(run)

      expect(outcomes.last).to eq(%w[replied yes])
      expect(conversation.reload.priority).to be_nil
    end

    it 'does not act long after the wait was due' do
      described_class.perform_now(run)

      travel 5.days
      described_class.perform_now(run)

      expect(run.reload).to be_cancelled
    end
  end

  context 'when an action fails' do
    let(:outsider) { create(:user, account: account) }
    let(:steps) do
      [
        { id: 'resolve', type: 'action', action_name: 'resolve_conversation', next: 'assign' },
        { id: 'assign', type: 'action', action_name: 'assign_agent', action_params: [outsider.id], next: 'reply' },
        { id: 'reply', type: 'action', action_name: 'send_message', action_params: ['Hi'] }
      ]
    end

    it 'stops, reopens the conversation and leaves a private note' do
      described_class.perform_now(run)

      expect(run.reload).to be_failed
      expect(run.log.last).to include('step_id' => 'assign', 'outcome' => 'failed', 'error' => 'The agent could not be assigned')
      expect(conversation.reload).to be_open
      expect(conversation.messages.outgoing.where(private: false)).to be_empty
      expect(conversation.messages.where(private: true).last.content).to include(workflow.name)
    end
  end

  context 'with an API call' do
    let(:url) { 'https://api.example.com/refunds' }
    let(:api_call) do
      { id: 'call', type: 'api_call', method: 'POST', url: url, data: 'fields', next: 'reply',
        headers: [{ name: 'X-Api-Key', value: 'test-key' }],
        fields: [{ name: 'email', value: '{{contact.email}}' }, { name: 'text', value: '{{message.content}}' }] }
    end
    let(:reply_text) { 'Your reference is {{reply.refund.reference}}' }
    let(:steps) { [api_call, { id: 'reply', type: 'action', action_name: 'send_message', action_params: [reply_text] }] }

    before do
      allow(Resolv).to receive(:getaddresses).and_call_original
      allow(Resolv).to receive(:getaddresses).with('api.example.com').and_return(['93.184.216.34'])
    end

    it 'sends the chosen fields and uses the answer in a later message' do
      request = stub_request(:post, url)
                .with(headers: { 'X-Api-Key' => 'test-key', 'Content-Type' => 'application/json' },
                      body: { email: conversation.contact.email, text: 'What are the fees?' }.to_json)
                .to_return(status: 201, body: { refund: { reference: 'REF_123' } }.to_json)

      described_class.perform_now(run)

      expect(request).to have_been_requested.once
      expect(run.reload).to be_completed
      expect(run.log.first).to include('outcome' => 'done', 'reply' => { 'refund' => { 'reference' => 'REF_123' } })
      expect(conversation.messages.outgoing.last.content).to eq('Your reference is REF_123')
    end

    it 'sends all conversation details when asked to' do
      api_call[:data] = 'conversation'
      request = stub_request(:post, url)
                .with(body: hash_including('id' => conversation.display_id, 'event' => 'workflow.message_created'))
                .to_return(body: { refund: { reference: 'REF' } }.to_json)

      described_class.perform_now(run)

      expect(request).to have_been_requested
    end

    it 'puts escaped values in the address of a GET request' do
      message.update!(content: 'a&b=/c')
      api_call.merge!(method: 'GET', url: "#{url}/{{message.content}}?v=1", fields: [{ name: 'text', value: '{{message.content}}' }])
      request = stub_request(:get, "#{url}/a%26b%3D%2Fc?v=1&text=a%26b%3D%2Fc").to_return(body: { refund: { reference: 'REF' } }.to_json)

      described_class.perform_now(run)

      expect(request).to have_been_requested
      expect(run.reload).to be_completed
    end

    it 'stops and hands over when the API answers with an error' do
      stub_request(:post, url).to_return(status: [500, 'Internal Server Error'])

      described_class.perform_now(run)

      expect(run.reload).to be_failed
      expect(run.log.last).to include('step_id' => 'call', 'outcome' => 'failed', 'error' => '500 Internal Server Error')
      expect(conversation.reload).to be_open
      expect(conversation.messages.where(private: true).last.content).to include(workflow.name)
      expect(conversation.messages.outgoing.where(private: false)).to be_empty
    end

    it 'does not call private addresses' do
      allow(Resolv).to receive(:getaddresses).with('api.example.com').and_return(['10.0.0.1'])

      described_class.perform_now(run)

      expect(run.reload).to be_failed
      expect(a_request(:post, url)).not_to have_been_made
    end

    it 'hands over instead of sending a message with a missing value' do
      stub_request(:post, url).to_return(body: '{}')

      described_class.perform_now(run)

      expect(run.reload).to be_failed
      expect(run.log.last).to include('step_id' => 'reply', 'outcome' => 'failed')
      expect(conversation.messages.outgoing.where(private: false)).to be_empty
    end

    it 'does not fill in variables that arrive in the answer' do
      stub_request(:post, url).to_return(body: { refund: { reference: '{{contact.email}}' } }.to_json)

      described_class.perform_now(run)

      expect(conversation.messages.outgoing.last.content).not_to include(conversation.contact.email)
    end

    it 'keeps the answer over a wait' do
      stub_request(:post, url).to_return(body: { refund: { reference: 'REF' } }.to_json)
      steps.first[:next] = 'wait'
      steps << { id: 'wait', type: 'wait', minutes: 60, next: 'reply' }
      described_class.perform_now(run)

      travel 61.minutes
      described_class.perform_now(run)

      expect(conversation.messages.outgoing.last.content).to eq('Your reference is REF')
    end
  end

  it 'stops instead of taking the No branch when a condition is no longer supported' do
    run.definition['steps'][0]['conditions'][0]['attribute_key'] = 'deleted_attribute'
    run.save!

    described_class.perform_now(run)

    expect(run.reload).to be_failed
    expect(conversation.messages.where(private: true)).to exist
  end

  context 'with a details check' do
    let(:steps) do
      details = [{ name: 'Admission number', value: 'ABC/1234/2024' }, { name: 'Course or unit', value: 'COMP 101, Diploma' }]
      [
        { id: 'details', type: 'details', details: details, yes: 'resolve', no: 'ask' },
        { id: 'ask', type: 'action', action_name: 'send_message', action_params: ["Please send:\n{{missing_details}}"] },
        { id: 'resolve', type: 'action', action_name: 'resolve_conversation' }
      ]
    end

    it 'asks only for what is missing' do
      message.update!(content: 'My marks are missing, I am SCT/0042/2023')

      described_class.perform_now(run)

      expect(outcomes).to eq([%w[details no], %w[ask done]])
      expect(run.log.first['missing']).to eq(['Course or unit'])
      expect(conversation.messages.outgoing.last.content).to eq("Please send:\n- Course or unit")
    end

    it 'follows the Yes branch when everything was given' do
      message.update!(content: 'My marks for MATH 204 are missing, I am SCT/0042/2023')

      described_class.perform_now(run)

      expect(outcomes).to eq([%w[details yes], %w[resolve done]])
    end
  end

  context 'with an answer check' do
    let(:steps) do
      [
        { id: 'answer', type: 'answer', match: 'close', yes: 'send', no: 'note' },
        { id: 'send', type: 'action', action_name: 'send_message', action_params: ["Hi {{contact.name}},\n\n{{answer}}"] },
        { id: 'note', type: 'action', action_name: 'add_private_note', action_params: ['No saved answer'] }
      ]
    end

    before { create(:knowledge_answer, account: conversation.account, question: 'What are the fees?', answer: 'Fees are {{500}}.') }

    it 'sends the answer that was found' do
      message.update!(content: 'How much are the fees?')
      conversation.contact.update!(name: 'Mary')

      described_class.perform_now(run)

      expect(outcomes).to eq([%w[answer yes], %w[send done]])
      expect(conversation.messages.outgoing.last.content).to eq("Hi Mary,\n\nFees are { {500}}.")
    end

    it 'follows the No branch when there is none' do
      message.update!(content: 'Do you have a library?')

      described_class.perform_now(run)

      expect(outcomes).to eq([%w[answer no], %w[note done]])
      expect(run.log.first).not_to have_key('answer')
    end
  end

  context 'with a business hours check' do
    let(:steps) { [{ id: 'hours', type: 'business_hours' }] }

    it 'uses the working hours of the inbox' do
      inbox.update!(working_hours_enabled: true)
      inbox.working_hours.each { |day| day.update!(closed_all_day: true, open_all_day: false) }

      described_class.perform_now(run)

      expect(outcomes).to eq([%w[hours no]])
    end
  end

  context 'with a separate workflow for each email inbox' do
    let(:work_inbox) { create(:channel_email, account: account).inbox }
    let(:personal_inbox) { create(:channel_email, account: account).inbox }

    def create_inbox_workflow(selected_inbox, reply, event_name)
      steps = [
        { id: 'inbox', type: 'condition', yes: 'reply',
          conditions: [{ attribute_key: 'inbox_id', filter_operator: 'equal_to', values: [selected_inbox.id], query_operator: nil }] },
        { id: 'reply', type: 'action', action_name: 'send_message', action_params: [reply] }
      ]
      create(:workflow, account: account, event_name: event_name, definition: { start: 'inbox', steps: steps })
    end

    def replies_in(selected_inbox, event_name)
      conversation = create(:conversation, account: account, inbox: selected_inbox)
      message = create(:message, account: account, conversation: conversation, message_type: :incoming)
      event = Events::Base.new(event_name, Time.zone.now, { conversation: conversation, message: message })
      WorkflowListener.instance.public_send(event.method_name, event)
      conversation.workflow_runs.each { |workflow_run| described_class.perform_now(workflow_run) }
      conversation.messages.outgoing.pluck(:content)
    end

    %w[message.created conversation.created].each do |event_name|
      it "replies only with the workflow of the receiving inbox on #{event_name}" do
        create_inbox_workflow(work_inbox, 'Work reply', event_name.tr('.', '_'))
        create_inbox_workflow(personal_inbox, 'Personal reply', event_name.tr('.', '_'))

        expect(replies_in(work_inbox, event_name)).to eq(['Work reply'])
        expect(replies_in(personal_inbox, event_name)).to eq(['Personal reply'])
        expect(replies_in(inbox, event_name)).to be_empty
      end
    end
  end
end
