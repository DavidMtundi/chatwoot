# Reads a website page or PDF and makes its sections searchable. While a page is read again, customers
# still get its previous text. A page that can no longer be read stops being used.
class Knowledge::ReadDocumentJob < ApplicationJob
  MAX_SECTIONS = 1_000
  FETCH_FAILURES = {
    'SafeFetch::UnsupportedContentTypeError' => 'unsupported',
    'SafeFetch::FileTooLargeError' => 'too_large'
  }.freeze

  queue_as :low
  discard_on ActiveJob::DeserializationError
  retry_on SafeFetch::FetchError, wait: 1.minute, attempts: 3 do |job, _error|
    job.arguments.first.update!(status: :failed, failure_reason: 'unreachable')
  end

  def perform(document)
    text = Knowledge::DocumentReader.new(document).perform
    sections = Knowledge::ArticleSections.new(text).perform.first(MAX_SECTIONS)

    document.transaction do
      KnowledgePassage.replace_for(document, sections.flat_map { |section| passages(section, text.title) })
      document.update!(title: text.title, status: :ready, failure_reason: nil, sections_count: sections.size, read_at: Time.current)
    end
  rescue Knowledge::UnreadableError => e
    document.update!(status: :failed, failure_reason: e.reason)
  rescue SafeFetch::FetchError
    raise
  rescue SafeFetch::Error => e
    document.update!(status: :failed, failure_reason: FETCH_FAILURES.fetch(e.class.name, 'unreachable'))
  end

  private

  # A document covers many topics, so "Hostel fees" in "Student handbook" must also be found without the title.
  def passages(section, title)
    heading = section[:phrase].delete_prefix("#{title} ")
    phrases = heading.include?(' ') ? [section[:phrase], heading] : [section[:phrase]]
    phrases.uniq.map { |phrase| { phrase: phrase, content: section[:content] } }
  end
end
