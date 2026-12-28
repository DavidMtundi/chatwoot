class Email::BaseBuilder
  include EmailAddressParseable

  pattr_initialize [:inbox!]

  private

  def channel
    @channel ||= inbox.channel
  end

  def account
    @account ||= inbox.account
  end

  def conversation
    @conversation ||= message.conversation
  end

  def custom_sender_name
    message&.sender&.available_name
  end

  def sender_name(sender_email)
    # Friendly: <agent_name> from <business_name>
    # Professional, or a message no person sent: <business_name>
    if inbox.friendly? && custom_sender_name.present?
      Email::SenderNameBuilder.new(
        account: account,
        sender: message&.sender,
        sender_email: sender_email,
        sender_name: custom_sender_name,
        business_name: business_name
      ).build
    else
      format_email_with_name(business_name, sender_email)
    end
  end

  def business_name
    inbox.sanitized_business_name
  end

  def account_support_email
    # Parse the email to ensure it's in the correct format, the user
    # can save it in the format "Name <email@domain.com>"
    parse_email(account.support_email)
  end
end
