class Workflows::RunService
  def initialize(run)
    @run = run
    @definition = Workflows::Definition.new(run.definition)
  end

  def perform
    while (step = @definition.step(@run.current_step_id))
      return pause(step) if step['type'] == 'wait'

      case step['type']
      when 'action' then act(step)
      when 'api_call' then call_api(step)
      when 'details' then check_details(step)
      else decide(step)
      end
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
    action_service.perform(step['action_name'], action_params(step))
    advance(step, 'done', step['next'])
  end

  def call_api(step)
    reply = Workflows::ApiCallService.new(@run, step).perform
    advance(step, 'done', step['next'], reply: reply)
  end

  def action_params(step)
    renderer = Workflows::TextRenderer.new(@run)
    case step['action_name']
    when 'send_message', 'add_private_note'
      step['action_params'].map { |text| renderer.render_message(text) }
    when 'send_email_to_team'
      step['action_params'].map { |params| params.merge('message' => renderer.render_message(params['message'])) }
    else
      step['action_params']
    end
  end

  def decide(step)
    outcome = decision_service.perform(step) ? 'yes' : 'no'
    advance(step, outcome, step[outcome])
  end

  # The names are kept in the log for the {{missing_details}} variable.
  def check_details(step)
    missing = decision_service.missing_details(step)
    outcome = missing.empty? ? 'yes' : 'no'
    advance(step, outcome, step[outcome], missing: missing)
  end

  def pause(step)
    resume_at = step['minutes'].minutes.from_now
    @run.add_log(log_entry(step, 'waiting').merge(resume_at: resume_at.to_i))
    @run.update!(status: :waiting, current_step_id: step['next'], resume_at: resume_at)
    Workflows::ExecuteRunJob.set(wait_until: resume_at).perform_later(@run)
  end

  def advance(step, outcome, next_id, details = {})
    @run.add_log(log_entry(step, outcome).merge(details))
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
