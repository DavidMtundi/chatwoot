# Lets the automation condition services evaluate the conditions of one workflow step.
class Workflows::ConditionSet
  class UnsupportedConditionError < StandardError; end

  UNSUPPORTED_ATTRIBUTES = [Captain::AutomationConditionService::ATTRIBUTE_KEY].freeze
  UNSUPPORTED_OPERATORS = %w[attribute_changed].freeze

  attr_reader :account, :conditions, :id

  def initialize(account:, conditions:, id: nil)
    @account = account
    @conditions = conditions
    @id = id
  end

  def supported?
    return false if conditions.any? do |condition|
      UNSUPPORTED_ATTRIBUTES.include?(condition['attribute_key']) || UNSUPPORTED_OPERATORS.include?(condition['filter_operator'])
    end

    AutomationRules::ConditionValidationService.new(self).perform
  end

  # The filter service reports an invalid condition as "no match". A workflow must stop instead of taking the No path.
  def match?(conversation, message)
    raise UnsupportedConditionError, 'A condition is no longer supported' unless supported?

    AutomationRules::ConditionsFilterService.new(self, conversation, { message: message }).perform.present?
  end

  def authorization_error!
    raise UnsupportedConditionError, 'A condition is no longer supported'
  end
end
