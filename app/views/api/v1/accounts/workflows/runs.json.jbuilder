json.payload do
  json.array! @runs do |run|
    json.id run.id
    json.status run.status
    json.conversation_id run.conversation.display_id
    json.log run.log
    json.resume_at run.resume_at&.to_i
    json.created_at run.created_at.to_i
  end
end
json.meta do
  json.total_count @runs.total_count
  json.current_page @runs.current_page
end
