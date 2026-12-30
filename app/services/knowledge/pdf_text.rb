require 'open3'

# The text of a PDF as Markdown. A PDF has no headings of its own, so short lines in larger or bold type
# count as headings.
class Knowledge::PdfText
  MAX_PAGES = 300
  TIMEOUT_SECONDS = 60
  HEADING_LENGTH = 120
  LARGER = 1.12

  Line = Data.define(:text, :page, :top, :height, :size, :bold)

  def initialize(path)
    @path = path
  end

  def perform
    lines = Nokogiri::XML(layout) { |config| config.recover.nonet }.css('page').flat_map { |page| lines_on(page) }
    body_size = body_size(lines)
    blocks(lines, body_size).map { |block, heading| heading ? "## #{block.map(&:text).join(' ')}" : block.map(&:text).join("\n") }.join("\n\n")
  end

  private

  def layout
    output, status = Open3.capture2('timeout', TIMEOUT_SECONDS.to_s, 'pdftohtml', '-xml', '-i', '-q', '-stdout', '-l', MAX_PAGES.to_s, @path,
                                    err: File::NULL)
    raise Knowledge::UnreadableError, 'unreadable' unless status.success?

    output
  end

  # Pieces that share a baseline belong to one line, such as the cells of a table row.
  def lines_on(page)
    pieces = page.css('text').reject { |piece| piece.text.blank? }
    rows = pieces.slice_when { |a, b| (a['top'].to_i - b['top'].to_i).abs > 3 }
    rows.map { |row| line(row, page['number'].to_i) }
  end

  def line(pieces, page_number)
    first = pieces.first
    Line.new(text: pieces.map(&:text).join(' ').squish, page: page_number, top: first['top'].to_i, height: first['height'].to_i,
             size: font_size(first), bold: pieces.all? { |piece| bold?(piece) })
  end

  def bold?(piece)
    piece.css('b').text.strip == piece.text.strip
  end

  def font_size(piece)
    @font_sizes ||= piece.document.css('fontspec').to_h { |font| [font['id'], font['size'].to_f] }
    @font_sizes.fetch(piece['font'], 0)
  end

  # The size most of the text is set in.
  def body_size(lines)
    lines.group_by(&:size).transform_values { |same_size| same_size.sum { |line| line.text.length } }.max_by(&:last)&.first
  end

  def blocks(lines, body_size)
    lines.slice_when { |a, b| new_block?(a, b, body_size) }.map { |block| [block, heading?(block.first, body_size)] }
  end

  def new_block?(line, following, body_size)
    return true if heading?(line, body_size) != heading?(following, body_size)
    return true if line.text.end_with?('?') && heading?(line, body_size)

    line.page == following.page && following.top - line.top > line.height * 1.8
  end

  def heading?(line, body_size)
    line.text.length <= HEADING_LENGTH && line.text.match?(/[[:alpha:]]/) && (line.size > body_size * LARGER || line.bold)
  end
end
