class Migration::IndexKnowledgeArticlesJob < ApplicationJob
  queue_as :low

  def perform
    Article.published.find_each { |article| Knowledge::IndexArticleJob.perform_later(article) }
  end
end
