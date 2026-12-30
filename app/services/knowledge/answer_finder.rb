# Finds the answer to a customer's message in what the business has written: saved answers first, then
# Help Center articles, website pages and PDFs. Returns nil unless every question in the message has one clear answer, because
# leaving a message to a person is better than sending a wrong reply.
class Knowledge::AnswerFinder
  # "similar" also accepts one word more or less in a short question.
  MATCHES = { 'close' => 0.85, 'similar' => 0.78 }.freeze
  TEXT_LIMIT = 5_000
  MAX_QUESTIONS = 5
  CANDIDATE_LIMIT = 1_000
  # Emails break long lines, so only a shorter line ends a sentence.
  WRAPPED_LINE_LENGTH = 60
  SECTION_LENGTH = 1_200

  def initialize(account:, match: 'close')
    @account = account
    @threshold = MATCHES.fetch(match)
  end

  def perform(text)
    phrases = phrases_in(text.to_s.first(TEXT_LIMIT))
    return if phrases.count(&:asking?) > MAX_QUESTIONS

    passages = phrases.index_with { |phrase| passage_for(phrase) }
    return if passages.any? { |phrase, passage| phrase.asking? && passage.nil? }

    combined_reply(passages.values.compact.uniq)
  end

  private

  def combined_reply(passages)
    replies = passages.map { |passage| reply(passage) }
    replies.uniq.join("\n\n").presence if replies.all?
  end

  def phrases_in(text)
    sentences = lines(text).flat_map { |line| line.split(/(?<=[.?!])\s+/) }.grep(/[[:alnum:]]/)
    sentences.zip(Knowledge::Terms.extract(sentences)).filter_map do |sentence, terms|
      Knowledge::Phrase.new(sentence, terms) if terms.any?
    end
  end

  def lines(text)
    text.lines.slice_after { |line| line.strip.length < WRAPPED_LINE_LENGTH }.map { |wrapped| wrapped.map(&:strip).join(' ') }
  end

  def passage_for(phrase)
    scored = candidates(phrase).filter_map do |passage|
      score = phrase.similarity(Knowledge::Phrase.new(passage.phrase, passage.terms))
      [passage, score] if score >= @threshold
    end
    answers, sections = scored.partition { |passage, _score| passage.source_type == 'KnowledgeAnswer' }
    return clear_best(answers) if answers.any?

    clear_best(sections) if phrase.asking?
  end

  # A statement such as "I reset my password" must not get the answer to "How do I reset my password?".
  def candidates(phrase)
    passages = @account.knowledge_passages.sendable.sharing_terms(phrase.terms).order(:id).limit(CANDIDATE_LIMIT)
    return passages if phrase.asking?

    passages.reject { |passage| Knowledge::Phrase.new(passage.phrase, passage.terms).asking? }
  end

  def clear_best(scored)
    top_score = scored.map(&:last).max
    best = scored.filter_map { |passage, score| passage if score == top_score }
    best.first if best.uniq(&:content).one?
  end

  def reply(passage)
    return passage.content if passage.source_type == 'KnowledgeAnswer'

    url = page_url(passage.source)
    # Without a page to read the rest on, a shortened text would be an incomplete answer.
    return (passage.content if passage.content.length <= SECTION_LENGTH) if url.nil?

    "#{shorten(passage.content)}\n\n[#{passage.source.title.delete('[]')}](#{url})"
  end

  def page_url(source)
    return source.url if source.is_a?(KnowledgeDocument)

    Rails.application.routes.url_helpers.public_portal_article_url(source.portal.slug, source.slug)
  end

  def shorten(content)
    return content if content.length <= SECTION_LENGTH

    content.truncate(SECTION_LENGTH, separator: "\n\n", omission: "\n\n…")
  end
end
