class EnqueueKnowledgeArticleIndexing < ActiveRecord::Migration[8.0]
  def up
    Migration::IndexKnowledgeArticlesJob.perform_later
  end

  def down; end
end
