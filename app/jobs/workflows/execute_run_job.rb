class Workflows::ExecuteRunJob < ApplicationJob
  queue_as :medium

  discard_on ActiveJob::DeserializationError

  def perform(run)
    return unless run.claim!
    return run.cancelled! if run.overdue? || !run.workflow.active?

    Workflows::RunService.new(run).perform
  end
end
