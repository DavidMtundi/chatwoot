class Workflows::DecisionService
  TYPES = %w[condition business_hours replied details answer ai_sort ai_draft].freeze

  def initialize(conversation:, message:, since:, ai_deadline: nil)
    @conversation = conversation
    @message = message
    @since = since
    @ai_deadline = ai_deadline
  end

  def perform(step)
    case step['type']
    when 'condition' then condition_set(step).match?(@conversation, @message)
    when 'business_hours' then @conversation.inbox.working_now?
    when 'replied' then replied?(step['by'])
    when 'details' then missing_details(step).empty?
    when 'answer' then found_answer(step).present?
    end
  end

  def missing_details(step)
    Workflows::DetailsCheck.new(@conversation, step['details']).missing
  end

  def found_answer(step)
    Knowledge::AnswerFinder.new(account: @conversation.account, match: step['match']).perform(customer_message&.content)
  end

  def category(step)
    Workflows::MessageSorter.new(client: ai_client, categories: step['categories']).perform(customer_message)
  end

  def draft(step)
    drafter = Workflows::ReplyDrafter.new(client: ai_client, conversation: @conversation, guidance: step['guidance'])
    drafter.perform(customer_message)
  end

  private

  def customer_message
    @message || @conversation.messages.incoming.last
  end

  def ai_client
    Workflows::AiClient.new(account: @conversation.account, deadline: @ai_deadline)
  end

  def condition_set(step)
    Workflows::ConditionSet.new(account: @conversation.account, conditions: step['conditions'], id: step['id'])
  end

  def replied?(author)
    messages = @conversation.messages.where(created_at: @since.., private: false).where.not(id: @message&.id)
    return messages.incoming.exists? if author == 'customer'

    messages.outgoing.exists?(sender_type: 'User')
  end
end
