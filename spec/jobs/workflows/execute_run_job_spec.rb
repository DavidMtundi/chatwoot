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

  it 'stops instead of taking the No branch when a condition is no longer supported' do
    run.definition['steps'][0]['conditions'][0]['attribute_key'] = 'deleted_attribute'
    run.save!

    described_class.perform_now(run)

    expect(run.reload).to be_failed
    expect(conversation.messages.where(private: true)).to exist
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
end
