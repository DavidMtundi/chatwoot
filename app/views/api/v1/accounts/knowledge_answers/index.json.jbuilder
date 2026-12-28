json.payload do
  json.array! @answers do |answer|
    json.partial! 'api/v1/accounts/knowledge_answers/partials/knowledge_answer', formats: [:json], answer: answer
  end
end
