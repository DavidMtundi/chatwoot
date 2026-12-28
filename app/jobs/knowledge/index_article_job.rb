class Knowledge::IndexArticleJob < ApplicationJob
  queue_as :low
  discard_on ActiveJob::DeserializationError

  def perform(article)
    passages = article.published? ? Knowledge::ArticleSections.new(article).perform : []
    KnowledgePassage.replace_for(article, passages)
  end
end
