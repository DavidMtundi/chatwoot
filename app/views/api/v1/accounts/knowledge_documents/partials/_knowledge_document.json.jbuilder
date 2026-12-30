json.id document.id
json.title document.title
json.url document.url
json.file_name document.file.filename.to_s if document.file.attached?
json.status document.status
json.failure_reason document.failure_reason
json.sections_count document.sections_count
json.read_at document.read_at&.to_i
