class WorkflowDefinitionValidator < ActiveModel::Validator
  MAX_STEPS = 50
  WAIT_MINUTES = (1..43_200)
  REPLIED_BY = %w[agent customer].freeze

  def validate(record)
    @record = record
    @definition = record.definition
    return add_error('must contain a list of steps') unless well_formed?

    @steps = @definition['steps'].index_by { |step| step['id'] }
    return add_error('must contain at least one connected step') if @steps[@definition['start']].blank?

    validate_links
    @definition['steps'].each { |step| validate_step(step) }
  end

  private

  def add_error(message)
    @record.errors.add(:definition, message)
  end

  def well_formed?
    steps = @definition.is_a?(Hash) && @definition['steps']
    steps.is_a?(Array) && steps.size <= MAX_STEPS && steps.all?(Hash) && unique_ids?(steps.pluck('id'))
  end

  def unique_ids?(ids)
    ids.all? { |id| id.is_a?(String) && id.present? } && ids.uniq.size == ids.size
  end

  def validate_links
    targets = @steps.values.flat_map { |step| Workflows::Definition.links(step) }
    return add_error('has a connection to a missing step') unless targets.all? { |id| @steps.key?(id) }

    add_error('cannot loop back to an earlier step') if cycle?
  end

  # Repeatedly drops steps nothing points to; whatever is left at the end points back at itself.
  def cycle?
    remaining = @steps.dup
    loop do
      targeted = remaining.values.flat_map { |step| Workflows::Definition.links(step) }
      free_ids = remaining.keys - targeted
      return remaining.any? if free_ids.empty?

      remaining = remaining.except(*free_ids)
    end
  end

  def validate_step(step)
    case step['type']
    when *Workflows::DecisionService::TYPES then validate_decision(step)
    when 'wait' then validate_wait(step['minutes'])
    when 'action' then validate_action(step)
    when 'api_call' then validate_api_call(step)
    else add_error("has an unknown step type: #{step['type']}")
    end
  end

  # A business hours check has no settings to validate.
  def validate_decision(step)
    case step['type']
    when 'condition' then validate_conditions(step['conditions'])
    when 'replied' then validate_replied(step['by'])
    when 'details' then validate_details(step['details'])
    when 'answer' then validate_answer(step['match'])
    when 'ai_sort', 'ai_draft' then validate_ai(step)
    end
  end

  def validate_ai(step)
    if step['type'] == 'ai_sort'
      add_error('has an incomplete AI sorting step') unless Workflows::MessageSorter.valid?(step['categories'])
    else
      add_error('has AI style notes that are too long') unless Workflows::ReplyDrafter.valid_guidance?(step['guidance'])
    end
  end

  def validate_replied(sender)
    add_error('has a reply check with an unknown sender') unless REPLIED_BY.include?(sender)
  end

  def validate_details(details)
    add_error('has an incomplete details check') unless Workflows::DetailsCheck.valid?(details)
  end

  def validate_answer(match)
    add_error('has an answer check with an unknown match setting') unless Knowledge::AnswerFinder::MATCHES.key?(match)
  end

  def validate_api_call(step)
    add_error('has an incomplete API call') unless Workflows::ApiCallStep.new(step).valid?
  end

  def validate_wait(minutes)
    add_error('has a wait outside 1 minute to 30 days') unless minutes.is_a?(Integer) && WAIT_MINUTES.cover?(minutes)
  end

  def validate_conditions(conditions)
    return add_error('has a condition step without conditions') unless conditions.is_a?(Array) && conditions.any?
    return add_error('has an incomplete condition') unless conditions.all? { |condition| condition_shape?(condition) } && joined?(conditions)

    condition_set = Workflows::ConditionSet.new(account: @record.account, conditions: conditions)
    add_error('has a condition that is not supported') unless condition_set.supported?
  end

  def condition_shape?(condition)
    return false unless condition.is_a?(Hash) && condition['values'].is_a?(Array)

    condition.values_at('attribute_key', 'filter_operator').all?(String)
  end

  def joined?(conditions)
    *leading, last = conditions.pluck('query_operator')
    leading.all? { |operator| operator.to_s.downcase.in?(%w[and or]) } && last.blank?
  end

  def validate_action(step)
    name = step['action_name']
    params = step['action_params']
    return add_error("has an unknown action: #{name}") unless Workflows::ActionService::ACTIONS.include?(name)
    return if Workflows::ActionService::ACTIONS_WITHOUT_PARAMS.include?(name)

    add_error("has an incomplete action: #{name}") unless params.is_a?(Array) && params.any?(&:present?) && action_params_valid?(name, params)
  end

  def action_params_valid?(name, params)
    case name
    when 'send_webhook_event' then params.first.to_s.match?(%r{\Ahttps?://\S+\z})
    when 'send_email_to_team' then params.first.is_a?(Hash) && params.first['team_ids'].present? && params.first['message'].present?
    when 'add_label', 'remove_label' then params.all?(String)
    else true
    end
  end
end
