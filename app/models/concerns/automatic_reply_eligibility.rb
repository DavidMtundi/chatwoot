# Decides whether anything may be sent to the customer without a person writing it.
module AutomaticReplyEligibility
  extend ActiveSupport::Concern

  # Matched against the part before the @, as whole words: "billing-noreply" matches, "juno.reply" does not.
  UNATTENDED_ADDRESS = /
    (\A|[^a-z0-9])
    (no[-_.]?reply|do[-_.]?not[-_.]?reply|mailer-daemon|postmaster|bounces?|notifications?|newsletters?)
    ([^a-z0-9]|\z)
  /ix

  def automatic_replies_allowed?
    return true unless inbox.email?

    !unattended_address? && !last_incoming_message&.bulk_email?
  end

  private

  def unattended_address?
    contact&.email.to_s.split('@').first.to_s.match?(UNATTENDED_ADDRESS)
  end
end
