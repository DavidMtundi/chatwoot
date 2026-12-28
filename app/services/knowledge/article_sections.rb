# Splits an article at its headings, so a question gets the section that answers it and not the whole article.
class Knowledge::ArticleSections
  HEADING = /\A\#{1,6}\s+(.+?)[\s#]*\z/
  CODE_FENCE = /\A\s*(?:```|~~~)/

  def initialize(article)
    @article = article
  end

  def perform
    sections.filter_map do |heading, lines|
      content = lines.join.strip
      { phrase: phrase(heading).truncate(255), content: content } if content.present?
    end
  end

  private

  def sections
    in_code = false
    @article.content.to_s.lines.each_with_object([[nil, []]]) do |line, sections|
      in_code = !in_code if line.match?(CODE_FENCE)
      heading = line.chomp[HEADING, 1] unless in_code
      heading ? sections << [heading, []] : sections.last.last << line
    end
  end

  # "Requirements" says little without the title, while a question stands on its own.
  def phrase(heading)
    return @article.title if heading.nil?

    text = heading.delete('*_`')
    text.end_with?('?') ? text : "#{@article.title} #{text}"
  end
end
