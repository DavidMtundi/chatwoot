# Keeps the passages used to answer customers in step with the published article.
module ArticleKnowledge
  extend ActiveSupport::Concern

  included do
    has_many :knowledge_passages, as: :source, dependent: :delete_all

    after_commit :index_for_answers, on: [:create, :update], if: :answer_text_changed?
  end

  private

  def answer_text_changed?
    saved_change_to_title? || saved_change_to_content? || saved_change_to_status?
  end

  def index_for_answers
    Knowledge::IndexArticleJob.perform_later(self)
  end
end
