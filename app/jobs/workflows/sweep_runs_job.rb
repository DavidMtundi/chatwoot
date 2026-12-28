# Safety net for runs whose scheduled job was lost, and for workers that died mid-run.
class Workflows::SweepRunsJob < ApplicationJob
  queue_as :scheduled_jobs

  SWEEP_LIMIT = 1000

  def perform
    WorkflowRun.purge_finished!
    WorkflowRun.resumable.order(:updated_at).limit(SWEEP_LIMIT).each { |run| Workflows::ExecuteRunJob.perform_later(run) }
    WorkflowRun.crashed.order(:updated_at).limit(SWEEP_LIMIT).each { |run| Workflows::RunService.new(run).stop_crashed }
  end
end
