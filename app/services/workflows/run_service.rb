class Workflows::RunService
  def initialize(run)
    @run = run
    @definition = Workflows::Definition.new(run.definition)
  end

  def perform
    while (step = @definition.step(@run.current_step_id))
      return pause(step) if step['type'] == 'wait'

      step['type'] == 'action' ? act(step) : decide(step)
    end
    @run.completed!
  rescue StandardError => e
    ChatwootExceptionTracker.new(e, account: @run.account).capture_exception
    stop(step, e.message)
  end

  # Never repeats the step: it may already have sent something to the customer.
  def stop(step, reason)
    @run.add_log(log_entry(step, 'failed').merge(error: reason.truncate(200)))
    @run.failed!
    action_service.hand_over
  rescue StandardError => e
    ChatwootExceptionTracker.new(e, account: @run.account).capture_exception
  end

  def stop_crashed
    stop(@definition.step(@run.current_step_id), I18n.t('workflows.interrupted'))
  end

  private

  def act(step)
    action_service.perform(step['action_name'], step['action_params'])
    advance(step, 'done', step['next'])
  end

  def decide(step)
    outcome = decision_service.perform(step) ? 'yes' : 'no'
    advance(step, outcome, step[outcome])
  end

  def pause(step)
    resume_at = step['minutes'].minutes.from_now
    @run.add_log(log_entry(step, 'waiting').merge(resume_at: resume_at.to_i))
    @run.update!(status: :waiting, current_step_id: step['next'], resume_at: resume_at)
    Workflows::ExecuteRunJob.set(wait_until: resume_at).perform_later(@run)
  end

  def advance(step, outcome, next_id)
    @run.add_log(log_entry(step, outcome))
    @run.update!(current_step_id: next_id)
  end

  def log_entry(step, outcome)
    { step_id: step['id'], type: step['type'], action_name: step['action_name'], outcome: outcome }.compact
  end

  def action_service
    Workflows::ActionService.new(@run.workflow, @run.account, @run.conversation)
  end

  def decision_service
    Workflows::DecisionService.new(conversation: @run.conversation.reload, message: @run.message, since: @run.started_at)
  end
end
