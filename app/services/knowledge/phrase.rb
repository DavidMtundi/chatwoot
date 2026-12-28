# A sentence that can be compared with another one by meaning-carrying words.
class Knowledge::Phrase
  # Words that change what is asked. "When do I apply?" and "How do I apply?" are different questions.
  MARKERS = {
    not: /\b(?:not|cannot|never|without|unable)\b|n't\b/,
    when: /\b(?:when|deadline|due|what (?:time|date|day))\b/,
    where: /\b(?:where|location|located|directions)\b/,
    who: /\b(?:who|whom)\b/,
    why: /\bwhy\b/,
    how_long: /\bhow long\b/,
    how_many: /\bhow many\b/
  }.freeze
  ASKING = /
    \?\s*\z|
    \A\W*(?:how|what|when|where|who|whom|which|why|can|could|do|does|did|is|are|will|would|should|may)\b|
    \b(?:know|tell\sme|ask|asking|wondering|inquir\w+|enquir\w+|information|info|details)\b
  /x
  TYPO_LENGTH = 6

  attr_reader :terms

  def initialize(text, terms)
    @text = text.downcase.tr('’', "'")
    @terms = terms
  end

  def asking?
    @text.match?(ASKING)
  end

  # From 0 to 1. Words missing on either side lower it, so a question about more than was answered scores low.
  def similarity(other)
    return 0 if terms.empty? || other.terms.empty? || markers != other.markers

    shared = terms.count { |term| other.terms.any? { |other_term| same_word?(term, other_term) } }
    2.0 * shared / (terms.size + other.terms.size)
  end

  # Numbers count too: fees for 2025 are not the fees for 2026.
  def markers
    @markers ||= MARKERS.filter_map { |name, pattern| name if @text.match?(pattern) } + @text.scan(/\d+/).uniq.sort
  end

  private

  # Allows for one missing or doubled letter in longer words, as in "admision".
  def same_word?(word, other_word)
    return true if word == other_word

    short, long = [word, other_word].sort_by(&:length)
    return false unless long.length >= TYPO_LENGTH && long.length == short.length + 1

    long.length.times.any? { |index| long[0...index] + long[(index + 1)..] == short }
  end
end
