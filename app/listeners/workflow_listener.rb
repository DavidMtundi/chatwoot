class WorkflowListener < BaseListener
  def message_created(event)
    message = event.data[:message]
    return if performed_by_automation?(event) || !message.incoming? || message.auto_reply_email?

    start_workflows(event, message.conversation, message)
  end

  def conversation_created(event)
    process_conversation_event(event, skip_auto_replies: true)
  end

  def conversation_opened(event)
    process_conversation_event(event, skip_auto_replies: true)
  end

  def conversation_resolved(event)
    process_conversation_event(event)
  end

  private

  def process_conversation_event(event, skip_auto_replies: false)
    conversation = event.data[:conversation]
    return if performed_by_automation?(event)
    return if skip_auto_replies && conversation.additional_attributes['auto_reply'].present?

    start_workflows(event, conversation)
  end

  def start_workflows(event, conversation, message = nil)
    event_key = message ? "message:#{message.id}" : "#{event.method_name}:#{event.timestamp.to_f}"

    Workflow.active.where(account_id: conversation.account_id, event_name: event.method_name).find_each do |workflow|
      WorkflowRun.start(workflow: workflow, conversation: conversation, event_key: event_key, message: message)
    end
  end

  def performed_by_automation?(event)
    event.data[:performed_by].class.in?([AutomationRule, Workflow])
  end
end
