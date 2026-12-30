# Gets the title and text of a website page or PDF, as Markdown.
class Knowledge::DocumentReader
  Text = Data.define(:title, :content)

  PAGE_TYPES = %w[text/html application/xhtml+xml].freeze
  PDF_TYPE = 'application/pdf'.freeze
  # Questions are often set as plain or bold text, or as the button of a collapsed answer.
  QUESTION_LINE = /\A(?:[-*+]\s+)?[*_]*(?:\(?(?:Q\s?)?\d*[.:)]\s+)?[*_]*((?!#|[-*+]\s)[^|\[\]]{8,200}?\?)[*_]*\s*\z/
  NUMBERED_BOLD_LINE = /\A\*\*\(?\d+[.)]\s+([^*]{3,200})\*\*\s*\z/

  def initialize(document)
    @document = document
  end

  def perform
    text = @document.file.attached? ? read_file : read_url
    raise Knowledge::UnreadableError, 'no_text' unless text.content.match?(/[[:alpha:]]/)

    text.with(content: mark_headings(text.content))
  end

  private

  def read_file
    @document.file.open { |file| Text.new(title: @document.title, content: Knowledge::PdfText.new(file.path).perform) }
  end

  def read_url
    SafeFetch.fetch(@document.url, max_bytes: KnowledgeDocument::MAX_FILE_SIZE, allowed_content_type_prefixes: [],
                                   allowed_content_types: [*PAGE_TYPES, PDF_TYPE]) do |result|
      if result.content_type == PDF_TYPE
        Text.new(title: @document.title, content: Knowledge::PdfText.new(result.tempfile.path).perform)
      else
        page = Knowledge::PageText.new(result.tempfile.read)
        Text.new(title: page.title || @document.title, content: page.content)
      end
    end
  end

  def mark_headings(content)
    content.lines.map { |line| line.chomp.sub(QUESTION_LINE, '## \1').sub(NUMBERED_BOLD_LINE, '## \1') }.join("\n")
  end
end
