# The main text of a website page as Markdown, without menus, footers and forms.
class Knowledge::PageText
  CLUTTER = 'script, style, noscript, template, svg, iframe, nav, footer, form, aside, dialog, ' \
            '[role="navigation"], [role="banner"], [role="contentinfo"], [aria-label="breadcrumb"], body > header'.freeze
  # The labels of collapsed answers, which would otherwise read as ordinary text.
  QUESTION_LABELS = 'summary, dt, button, [role="button"], [role="tab"]'.freeze

  def initialize(html)
    @page = Nokogiri::HTML(html)
  end

  def title
    title = @page.at_css('h1')&.text.presence || @page.at_css('title')&.text
    title.to_s.squish.truncate(255).presence
  end

  def content
    main = (@page.at_css('main, [role="main"]') || @page.at_css('body') || @page).dup
    main.css(CLUTTER).remove
    remove_link_lists(main)
    label_questions(main)
    main.css('h1, img').remove
    # Pages indent text with these, but an email would show it as a quoted message.
    main.css('blockquote').each { |quote| quote.name = 'div' }
    # A link inside the page or relative to it would not work in an email.
    main.css('a:not([href^="http"]):not([href^="mailto:"]):not([href^="tel:"])').each { |link| link.replace(link.children) }
    ReverseMarkdown.convert(main.to_html, unknown_tags: :bypass).strip
  end

  private

  # Contents and "related questions" lists. Their questions are answered elsewhere, so the next entry would pass for the answer.
  def remove_link_lists(main)
    main.css('li').each do |item|
      link = item.at_css('a[href]:not([href^="http"]):not([href^="mailto:"]):not([href^="tel:"])')
      item.remove if link && link.text.squish == item.text.squish
    end
  end

  def label_questions(main)
    main.css(QUESTION_LABELS).each do |label|
      text = label.text.squish
      next if label.ancestors('h2, h3, h4, h5, h6').any?

      text.end_with?('?') ? label.replace(heading(text)) : (label.remove if label.name == 'button')
    end
  end

  def heading(text)
    Nokogiri::XML::Node.new('h3', @page).tap { |node| node.content = text }
  end
end
