# Fills in variables such as {{contact.email}}, {{message.content}} and {{reply.reference}}, where
# `reply` is what the latest API call of the run answered. {{missing_details}} lists what the latest
# details check did not find, and {{answer}} is what the latest knowledge check found.
class Workflows::TextRenderer
  class MissingValueError < StandardError; end

  # Values only a workflow run knows. Every other variable is filled in when a message is created.
  RUN_VARIABLES = /\{\{\s*(reply|message|missing_details|answer)\b/

  def initialize(run)
    @run = run
    @conversation = run.conversation
  end

  # A missing value raises, so an incomplete text is never sent. The block can escape each value.
  def render(text, &)
    template = Liquid::Template.parse(text)
    result = template.render(variables, strict_variables: true, global_filter: ->(value) { format_value(value, &) })
    raise MissingValueError, "\"#{text.truncate(80)}\" could not be filled in: #{template.errors.first.message}" if template.errors.any?

    result
  end

  # Creating a message fills in variables once more, so braces inside the values are separated to
  # keep a customer or an API from adding variables of their own.
  def render_message(text)
    return text unless text.match?(RUN_VARIABLES)

    render(text) { |value| value.gsub(/\{(?=[{%])/, '{ ') }
  end

  private

  def format_value(value)
    text = value.is_a?(Hash) || value.is_a?(Array) ? value.to_json : value.to_s
    block_given? ? yield(text) : text
  end

  def variables
    @variables ||= {
      'contact' => ContactDrop.new(@conversation.contact),
      'agent' => UserDrop.new(@conversation.assignee),
      'conversation' => ConversationDrop.new(@conversation),
      'inbox' => InboxDrop.new(@conversation.inbox),
      'account' => AccountDrop.new(@run.account),
      'message' => { 'content' => message&.content },
      'reply' => latest_logged('reply') || {},
      'missing_details' => latest_logged('missing')&.map { |name| "- #{name}" }&.join("\n"),
      'answer' => latest_logged('answer')
    }.compact
  end

  def message
    @run.message || @conversation.messages.incoming.last
  end

  def latest_logged(key)
    @run.log.reverse.find { |entry| entry.key?(key) }&.fetch(key)
  end
end
