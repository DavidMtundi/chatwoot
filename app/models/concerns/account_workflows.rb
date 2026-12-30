module AccountWorkflows
  extend ActiveSupport::Concern

  included do
    has_many :workflows, dependent: :destroy_async
    has_many :knowledge_answers, dependent: :destroy_async
    has_many :knowledge_documents, dependent: :destroy_async
    has_many :knowledge_passages, dependent: :delete_all
  end
end
