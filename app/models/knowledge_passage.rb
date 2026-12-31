# One searchable piece of what the business knows: a way of asking a saved question, or a section of a
# Help Center article, website page or PDF. Every kind of source is stored in this shape, so search treats them alike.
class KnowledgePassage < ApplicationRecord
  include PgSearch::Model

  belongs_to :account
  belongs_to :source, polymorphic: true

  # Customers must not be sent text from articles they could not open themselves.
  scope :sendable, lambda {
    public_articles = Article.published.where(portal: Portal.active.where(password_digest: nil))
    where(source_type: 'KnowledgeAnswer')
      .or(where(source_type: 'Article', source_id: public_articles.select(:id)))
      .or(where(source_type: 'KnowledgeDocument', source_id: KnowledgeDocument.not_failed.select(:id)))
  }
  scope :sharing_terms, ->(terms) { where(arel_table[:terms].overlaps(terms)) }

  pg_search_scope(
    :matching_words,
    against: { phrase: 'A', content: 'B' },
    using: { tsearch: { dictionary: 'english', any_word: true, normalization: 2 } }
  )

  # Takes passages as hashes with a phrase and its content.
  def self.replace_for(source, passages)
    terms = Knowledge::Terms.extract(passages.pluck(:phrase))
    rows = passages.zip(terms).map do |passage, passage_terms|
      passage.merge(account_id: source.account_id, source_type: source.class.name, source_id: source.id, terms: passage_terms)
    end

    transaction do
      where(source: source).delete_all
      create!(rows)
    end
  end
end
