# Reads the headers that mark an email as sent by a machine rather than a person.
module AutomatedMailDetection
  def auto_reply?
    auto_submitted? || x_auto_reply?
  end

  # Newsletters and other mass mail. Google Groups adds the same headers to ordinary
  # customer emails sent to a shared address, so mail that came through a group is not counted.
  def bulk?
    return false if header_value('X-Google-Group-Id').present?

    header_value('List-Unsubscribe').present? || header_value('Precedence').to_s.casecmp?('bulk')
  end

  private

  def auto_submitted?
    auto_submitted = header_value('Auto-Submitted')
    auto_submitted.present? && auto_submitted != 'no'
  end

  def x_auto_reply?
    header_value('X-Autoreply') == 'yes'
  end
end
