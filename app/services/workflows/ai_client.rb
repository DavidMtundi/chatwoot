# Asks the account's own OpenAI connection a question and returns the reply as a hash in the given shape.
class Workflows::AiClient
  class Error < StandardError; end

  TIMEOUT = 30
  PROVIDER_ERRORS = [RubyLLM::Error, RubyLLM::ConfigurationError, RubyLLM::ModelNotFoundError, Faraday::Error].freeze

  # With a deadline, a request gets only the time that is left and is not retried.
  def initialize(account:, deadline: nil)
    @account = account
    @deadline = deadline
  end

  def ask(feature:, instructions:, text:, schema:)
    reply = Llm::Config.with_api_key(api_key, api_base: Integrations::Openai::KeyValidator.api_base) do |context|
      limit_time(context.config)
      chat_for(context, feature).with_instructions(instructions).with_schema(schema).ask(text).parsed
    end
    raise Error, I18n.t('workflows.ai.unreadable') unless reply.is_a?(Hash)

    reply
  rescue JSON::ParserError
    raise Error, I18n.t('workflows.ai.unreadable')
  rescue Faraday::TimeoutError
    raise Error, I18n.t('workflows.ai.timeout')
  rescue *PROVIDER_ERRORS => e
    raise Error, I18n.t('workflows.ai.failed', reason: e.message)
  end

  private

  def api_key
    hook = @account.hooks.enabled.find_by(app_id: 'openai')
    hook&.settings&.dig('api_key').presence || raise(Error, I18n.t('workflows.ai.not_connected'))
  end

  def limit_time(config)
    config.request_timeout = @deadline ? [@deadline - Time.current, 1].max : TIMEOUT
    config.max_retries = @deadline ? 0 : 1
  end

  def chat_for(context, feature)
    model = Llm::FeatureRouter.resolve(feature: feature, account: @account)[:model]
    effort = Llm::FeatureRouter.reasoning_effort(feature: feature, model: model)
    chat = context.chat(model: model)
    effort ? chat.with_thinking(effort: effort) : chat
  end
end
