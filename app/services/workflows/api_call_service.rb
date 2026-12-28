# Calls the API of an "API call" step and returns its answer. Anything but a successful answer raises.
class Workflows::ApiCallService
  MAX_REPLY_SIZE = 100.kilobytes
  OPEN_TIMEOUT = 5

  def initialize(run, step)
    @run = run
    @step = Workflows::ApiCallStep.new(step)
    @renderer = Workflows::TextRenderer.new(run)
  end

  def perform
    SafeFetch.fetch(url, **request_options) { |result| parse(result.tempfile.read) }
  end

  private

  def request_options
    {
      method: @step.method,
      body: body,
      headers: headers,
      # Keeps API keys from following a redirect to another server.
      sensitive_headers: @step.headers.pluck('name'),
      open_timeout: OPEN_TIMEOUT,
      max_bytes: MAX_REPLY_SIZE,
      validate_content_type: false
    }
  end

  def url
    address = @renderer.render(@step.url) { |value| ERB::Util.url_encode(value) }
    return address unless @step.query? && @step.fields.any?

    uri = URI.parse(address)
    uri.query = [uri.query.presence, URI.encode_www_form(fields)].compact.join('&')
    uri.to_s
  end

  def headers
    defaults = { 'Accept' => 'application/json' }
    defaults['Content-Type'] = 'application/json' unless @step.query?
    defaults.merge(@step.headers.to_h { |header| header.values_at('name', 'value') })
  end

  def body
    return if @step.query?
    return fields.to_json unless @step.whole_conversation?

    @run.conversation.webhook_data.merge(event: "workflow.#{@run.workflow.event_name}").to_json
  end

  def fields
    @fields ||= @step.fields.to_h { |field| [field['name'], @renderer.render(field['value'])] }
  end

  def parse(answer)
    text = answer.force_encoding(Encoding::UTF_8).scrub
    JSON.parse(text)
  rescue JSON::ParserError
    text
  end
end
