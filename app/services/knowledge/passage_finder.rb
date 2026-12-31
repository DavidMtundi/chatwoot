# Finds the pieces of knowledge that share the most important words with a message, best first, as material
# for an AI reply. Looser than Knowledge::AnswerFinder, whose answers can be sent without anyone checking them.
class Knowledge::PassageFinder
  LIMIT = 6
  # One saved answer has a passage for every way of asking it, so more are read than are kept.
  CANDIDATE_LIMIT = 30
  WORD_LIMIT = 80

  def initialize(account)
    @account = account
  end

  def perform(text)
    words = text.downcase.scan(/[[:alnum:]]+/).uniq.first(WORD_LIMIT)
    return [] if words.empty?

    passages = KnowledgePassage.where(account_id: @account.id).sendable.matching_words(words.join(' ')).limit(CANDIDATE_LIMIT)
    passages.to_a.uniq(&:content).first(LIMIT)
  end
end
