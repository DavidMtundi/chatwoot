# Reduces texts to the word stems that carry their meaning: "How do I register for units?" becomes
# "regist" and "unit".
class Knowledge::Terms
  # Different words for the same question.
  COST = /\bhow much\b|\b(?:fees?|costs?|prices?|pricing|charges?|charged|tuition)\b/
  # Includes the words Knowledge::Phrase reads as markers.
  FILLER = /\b(?:
    hi|hello|hey|dear|sir|madam|team|good\s(?:morning|afternoon|evening|day)|please|kindly|thanks?|thank\syou|regards|
    know|tell|ask|asking|asked|want|wanted|need|get|getting|help|assist|like|would|could|may|wondering|possible|
    inquir\w+|enquir\w+|questions?|information|info|details|regarding|concerning|faqs?|frequently\sasked|
    located|location|directions|deadline|due
  )\b/x

  def self.extract(texts)
    return [] if texts.empty?

    columns = texts.each_with_index.map { |text, index| stems(clean(text)).as("text_#{index}") }
    rows = ApplicationRecord.connection.select_all(Arel::SelectManager.new.project(*columns)).cast_values
    texts.one? ? rows : rows.first
  end

  def self.clean(text)
    text.downcase.gsub(COST, ' cost ').gsub(FILLER, ' ')
  end

  def self.stems(text)
    vector = Arel::Nodes::NamedFunction.new('to_tsvector', [Arel::Nodes.build_quoted('english'), Arel::Nodes.build_quoted(text)])
    Arel::Nodes::NamedFunction.new('tsvector_to_array', [vector])
  end

  private_class_method :clean, :stems
end
