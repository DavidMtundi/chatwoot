# Finds private notes about a question, for the team to read. Notes can hold internal comments, so they are searched
# apart from Knowledge::AnswerFinder and must never be used in a reply to a customer.
class Knowledge::NoteFinder
  RESULT_LIMIT = 5
  RECENT_NOTES_LIMIT = 1_000
  TEXT_LIMIT = 1_000
  # The share of the question's words a note must mention.
  MINIMUM_MATCH = 0.5

  def initialize(account:)
    @account = account
  end

  def perform(text)
    question_terms = Knowledge::Terms.extract([text.to_s.first(Knowledge::AnswerFinder::TEXT_LIMIT)]).first
    return [] if question_terms.blank?

    matches = scored_notes(question_terms).select { |_note, score| score >= MINIMUM_MATCH }
    matches.sort_by { |note, score| [-score, -note.created_at.to_f] }.first(RESULT_LIMIT).map(&:first)
  end

  private

  def scored_notes(question_terms)
    notes = recent_notes.to_a
    note_terms = Knowledge::Terms.extract(notes.map { |note| note.content.first(TEXT_LIMIT) })
    notes.zip(note_terms).map do |note, terms|
      [note, (question_terms & terms).size.fdiv(question_terms.size)]
    end
  end

  # Notes added by a workflow or automation have no sender, and only repeat what the workflow says.
  def recent_notes
    @account.messages
            .where(private: true, message_type: :outgoing, sender_type: 'User')
            .where(created_at: Limits.search_time_range_limit_days.days.ago..)
            .where.not(content: [nil, ''])
            .includes(:sender, :conversation)
            .latest_first
            .limit(RECENT_NOTES_LIMIT)
  end
end
