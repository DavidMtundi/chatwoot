json.payload do
  json.array! @documents do |document|
    json.partial! 'api/v1/accounts/knowledge_documents/partials/knowledge_document', formats: [:json], document: document
  end
end
