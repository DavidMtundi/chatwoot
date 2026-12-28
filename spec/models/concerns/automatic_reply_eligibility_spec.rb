require 'rails_helper'

RSpec.describe AutomaticReplyEligibility do
  let(:account) { create(:account) }
  let(:inbox) { create(:channel_email, account: account).inbox }
  let(:contact) { create(:contact, account: account, email: 'ann@example.com') }
  let(:conversation) { create(:conversation, account: account, inbox: inbox, contact: contact) }

  def allowed_for?(email)
    contact.update!(email: email)
    conversation.reload.automatic_replies_allowed?
  end

  it 'refuses addresses nobody reads' do
    %w[noreply@a.com no-reply@a.com billing-noreply@a.com no_reply+1@a.com DoNotReply@a.com do-not-reply@a.com
       mailer-daemon@a.com notifications@a.com newsletter@a.com].each do |email|
      expect(allowed_for?(email)).to be(false), email
    end
  end

  it 'allows ordinary customers' do
    %w[ann@example.com juno.reply@a.com replybird@a.com info@noreply.com].each do |email|
      expect(allowed_for?(email)).to be(true), email
    end
  end

  it 'refuses newsletters sent from an ordinary address' do
    create(:message, account: account, inbox: inbox, conversation: conversation, message_type: :incoming,
                     content_attributes: { email: { bulk: true } })

    expect(conversation.automatic_replies_allowed?).to be(false)
  end

  it 'only applies to email inboxes' do
    chat = create(:conversation, account: account, contact: create(:contact, account: account, email: 'noreply@a.com'))

    expect(chat.automatic_replies_allowed?).to be(true)
  end

  it 'stops automation rules, greetings, surveys and auto-resolve messages' do
    contact.update!(email: 'noreply@a.com')
    inbox.update!(greeting_enabled: true, greeting_message: 'Hello', csat_survey_enabled: true)
    account.update!(auto_resolve_message: 'Closed')
    rule = create(:automation_rule, account: account, actions: [{ action_name: 'send_message', action_params: ['Hi'] }])
    message = create(:message, account: account, inbox: inbox, conversation: conversation, message_type: :incoming)

    AutomationRules::ActionService.new(rule, account, conversation).perform
    MessageTemplates::HookExecutionService.new(message: message).perform
    MessageTemplates::Template::AutoResolve.new(conversation: conversation).perform
    conversation.resolved!
    CsatSurveyService.new(conversation: conversation).perform

    expect(conversation.messages.where(message_type: [:outgoing, :template])).to be_empty
  end
end
