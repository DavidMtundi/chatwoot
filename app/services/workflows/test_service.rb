# Walks a workflow against an existing conversation and reports what each step would do, without doing it.
class Workflows::TestService
  def initialize(workflow:, conversation:)
    @workflow = workflow
    @conversation = conversation
    @message = conversation.messages.incoming.last if workflow.event_name == 'message_created'
    @definition = Workflows::Definition.new(workflow.definition)
  end

  def perform
    log = []
    step_id = @definition.start_id
    while (step = @definition.step(step_id))
      outcome = outcome_for(step)
      log << { step_id: step['id'], type: step['type'], action_name: step['action_name'], outcome: outcome, **findings(step) }.compact
      step_id = Workflows::DecisionService::TYPES.include?(step['type']) ? step[outcome] : step['next']
    end
    log
  end

  private

  def outcome_for(step)
    return 'not_sent' if step['action_name'] == 'send_message' && !@conversation.automatic_replies_allowed?
    return 'would_run' if %w[action api_call].include?(step['type'])
    return 'would_wait' if step['type'] == 'wait'

    decision_service.perform(step) ? 'yes' : 'no'
  end

  def findings(step)
    case step['type']
    when 'details' then { missing: decision_service.missing_details(step) }
    when 'answer' then { answer: decision_service.found_answer(step) }
    else {}
    end
  end

  def decision_service
    @decision_service ||= Workflows::DecisionService.new(
      conversation: @conversation, message: @message, since: @message&.created_at || @conversation.created_at
    )
  end
end
