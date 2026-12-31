json.answer @answer
json.notes @notes do |note|
  json.id note.id
  json.content note.content
  json.author note.sender&.name
  json.conversation_id note.conversation.display_id
end
