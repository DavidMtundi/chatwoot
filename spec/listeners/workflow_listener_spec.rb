require 'rails_helper'

describe WorkflowListener do
  include ActiveJob::TestHelper

  let(:listener) { described_class.instance }
  let(:account) { create(:account) }
  let(:conversation) { create(:conversation, account: account) }
  let(:message) { create(:message, account: account, conversation: conversation, message_type: :incoming) }
  let!(:workflow) { create(:workflow, account: account) }

  def message_event(message, data = {})
    Events::Base.new('message.created', Time.zone.now, { message: message }.merge(data))
  end

  it 'starts active workflows of the same account once per message' do
    create(:workflow, account: account, active: false)
    create(:workflow)

    expect { 2.times { listener.message_created(message_event(message)) } }.to change(WorkflowRun, :count).by(1)
    expect(WorkflowRun.last).to have_attributes(workflow: workflow, message: message, status: 'queued')
  end

  it 'ignores replies, automated replies and messages sent by automations' do
    outgoing = create(:message, account: account, conversation: conversation, message_type: :outgoing)
    auto_reply = create(:message, account: account, conversation: conversation, message_type: :incoming)
    allow(auto_reply).to receive(:auto_reply_email?).and_return(true)

    listener.message_created(message_event(outgoing))
    listener.message_created(message_event(auto_reply))
    listener.message_created(message_event(message, performed_by: workflow))
    listener.message_created(message_event(message, performed_by: create(:automation_rule, account: account)))

    expect(WorkflowRun.count).to eq(0)
  end

  it 'starts conversation workflows for each new occurrence of the event' do
    resolved = create(:workflow, account: account, event_name: 'conversation_resolved')

    [1.hour.ago, Time.zone.now].each do |time|
      listener.conversation_resolved(Events::Base.new('conversation.resolved', time, conversation: conversation))
    end

    expect(resolved.runs.count).to eq(2)
  end

  it 'stops starting runs once a conversation reaches the hourly limit' do
    create_list(:workflow_run, WorkflowRun::MAX_RUNS_PER_CONVERSATION, workflow: workflow, conversation: conversation, status: :completed)
    clear_enqueued_jobs

    expect { listener.message_created(message_event(message)) }.not_to have_enqueued_job(Workflows::ExecuteRunJob)
    expect(WorkflowRun.last).to be_skipped
  end
end
