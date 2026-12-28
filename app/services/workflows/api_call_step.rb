# The saved settings of an "API call" step.
class Workflows::ApiCallStep
  METHODS = %w[GET POST PUT PATCH DELETE].freeze
  # These carry their data in the address instead of a JSON body.
  QUERY_METHODS = %w[GET DELETE].freeze
  DATA = %w[conversation fields].freeze
  # Message details may fill in the path or query, but never choose the server.
  URL_FORMAT = %r{\Ahttps?://[^/?#\s{}]+([/?#].*)?\z}
  HEADER_NAME_FORMAT = /\A[\w-]+\z/

  attr_reader :method, :url, :headers, :fields

  def initialize(step)
    @method = step['method']
    @url = step['url']
    @headers = step['headers']
    @fields = step['fields']
    @data = step['data']
  end

  def valid?
    METHODS.include?(method) && DATA.include?(@data) && valid_url? && [headers, fields].all? { |list| pairs?(list) } &&
      valid_headers? && valid_templates?
  end

  def query?
    QUERY_METHODS.include?(method)
  end

  def whole_conversation?
    !query? && @data == 'conversation'
  end

  private

  def valid_url?
    url.is_a?(String) && url.match?(URL_FORMAT)
  end

  def pairs?(list)
    list.is_a?(Array) && list.all? { |pair| pair.is_a?(Hash) && pair.values_at('name', 'value').all?(String) && pair['name'].present? }
  end

  def valid_headers?
    headers.all? { |header| header['name'].match?(HEADER_NAME_FORMAT) && header['value'].present? && !header['value'].match?(/[\r\n]/) }
  end

  def valid_templates?
    [url, *fields.pluck('value')].each { |text| Liquid::Template.parse(text) }
    true
  rescue Liquid::Error
    false
  end
end
