class Workflows::ActionService < AutomationRules::ActionService
  class ActionFailedError < StandardError; end

  ACTIONS_WITHOUT_PARAMS = %w[remove_assigned_agent remove_assigned_team open_conversation pending_conversation resolve_conversation
                              snooze_conversation mute_conversation].freeze
  ACTIONS = (%w[send_message add_private_note add_label remove_label assign_agent assign_team change_priority send_email_to_team
                send_email_transcript send_webhook_event] + ACTIONS_WITHOUT_PARAMS).freeze

  # Unlike automation rules, a failed action is raised so the run can stop and be handed to a person.
  def perform(action_name, action_params)
    raise ActionFailedError, "Unknown action #{action_name}" unless ACTIONS.include?(action_name)

    Current.executed_by = @rule
    send(action_name, Array(action_params).map { |param| param.is_a?(Hash) ? param.with_indifferent_access : param })
  ensure
    Current.reset
  end

  def hand_over
    Current.executed_by = @rule
    add_private_note([I18n.t('workflows.hand_over_note', name: @rule.name)])
    @conversation.open! unless @conversation.open?
  ensure
    Current.reset
  end

  private

  def message_attribution
    {}
  end

  def assign_agent(agent_ids)
    super
    return if agent_ids.first == 'nil'
    raise ActionFailedError, 'The agent could not be assigned' if @conversation.reload.assignee_id.blank?
    return if agent_ids.first == 'last_responding_agent' || @conversation.assignee_id == agent_ids.first

    raise ActionFailedError, 'The agent could not be assigned'
  end

  def assign_team(team_ids)
    super
    return if %w[nil 0].include?(team_ids.first.to_s) || @conversation.reload.team_id == team_ids.first

    raise ActionFailedError, 'The team could not be assigned'
  end
end
