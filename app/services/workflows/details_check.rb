# Finds which details, such as an admission number, a customer has not given yet. Each detail has a
# name and comma-separated examples: one with digits stands for any text of the same shape, and one
# without digits is looked for as written.
class Workflows::DetailsCheck
  MAX_DETAILS = 10
  MESSAGE_LIMIT = 50
  # An example must match a whole value, not a piece of a longer code or number.
  VALUE_START = '(?<![[:alnum:]])(?<![[:alnum:]][/-])'.freeze
  VALUE_END = '(?![[:alnum:]]|[/-][[:alnum:]])'.freeze

  def self.valid?(details)
    details.is_a?(Array) && details.size.between?(1, MAX_DETAILS) && details.all? do |detail|
      detail.is_a?(Hash) && detail.values_at('name', 'value').all?(String) && detail['name'].present? && examples(detail).any?
    end
  end

  def self.examples(detail)
    detail['value'].split(',').map(&:strip).grep(/[[:alnum:]]/)
  end

  def initialize(conversation, details)
    @conversation = conversation
    @details = details
  end

  def missing
    @details.reject { |detail| saved?(detail) || written?(detail) }.pluck('name')
  end

  private

  # Custom attributes count when their key matches the name: "Admission number" is admission_number.
  def saved?(detail)
    key = detail['name'].parameterize(separator: '_')
    [@conversation, @conversation.contact].any? { |record| record.custom_attributes[key].present? }
  end

  def written?(detail)
    patterns = self.class.examples(detail).map { |example| example_pattern(example) }
    patterns << /#{Regexp.escape(detail['name'])}[ \t]*[:=][ \t]*[[:alnum:]]/i
    texts.any? { |text| patterns.any? { |pattern| text.match?(pattern) } }
  end

  def example_pattern(example)
    pattern = example.match?(/\d/) ? shape(example) : "(?i:#{Regexp.escape(example)})"
    /#{VALUE_START}(?:#{pattern})#{VALUE_END}/
  end

  # "ABC/1234" also finds "xyz-5678": the same number of letters and digits, however they are separated.
  # With a space between them the letters must be capitals, so "paid 500" is not taken for "COMP 101".
  def shape(example)
    [['[[:upper:]]', '[^[:alnum:]\n]{0,3}'], ['[[:alpha:]]', '[^[:alnum:]\s]{0,3}']].map do |letter, separator|
      example.scan(/[[:alpha:]]+|\d+|[^[:alpha:]\d]+/).map do |part|
        case part
        when /\d/ then "\\d{#{part.size}}"
        when /[[:alpha:]]/ then "#{letter}{#{part.size}}"
        else separator
        end
      end.join
    end.join('|')
  end

  def texts
    @texts ||= [
      @conversation.additional_attributes['mail_subject'],
      *@conversation.messages.incoming.reorder(created_at: :desc).limit(MESSAGE_LIMIT).pluck(:content)
    ].compact
  end
end
