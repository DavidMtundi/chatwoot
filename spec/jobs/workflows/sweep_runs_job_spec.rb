require 'rails_helper'

RSpec.describe Workflows::SweepRunsJob do
  let(:workflow) { create(:workflow) }

  it 'picks up due waits and lost runs only' do
    due = create(:workflow_run, workflow: workflow, status: :waiting, resume_at: 1.minute.ago)
    lost = create(:workflow_run, workflow: workflow, status: :queued, updated_at: 1.hour.ago)
    create(:workflow_run, workflow: workflow, status: :waiting, resume_at: 1.hour.from_now)
    create(:workflow_run, workflow: workflow, status: :queued)

    described_class.perform_now

    expect(Workflows::ExecuteRunJob).to have_been_enqueued.with(due)
    expect(Workflows::ExecuteRunJob).to have_been_enqueued.with(lost)
    expect(Workflows::ExecuteRunJob).to have_been_enqueued.exactly(2).times
  end

  it 'hands interrupted runs to a person without repeating the step' do
    run = create(:workflow_run, workflow: workflow, status: :running, updated_at: 1.hour.ago)

    described_class.perform_now

    expect(run.reload).to be_failed
    expect(run.conversation.messages.pluck(:content)).to contain_exactly(I18n.t('workflows.hand_over_note', name: workflow.name))
  end

  it 'removes old finished runs' do
    old = create(:workflow_run, workflow: workflow, status: :completed, updated_at: 31.days.ago)
    recent = create(:workflow_run, workflow: workflow, status: :completed)

    described_class.perform_now

    expect(WorkflowRun.all).to include(recent)
    expect(WorkflowRun.exists?(old.id)).to be(false)
  end
end
