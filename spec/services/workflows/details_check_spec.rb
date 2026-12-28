require 'rails_helper'

RSpec.describe Workflows::DetailsCheck do
  let(:conversation) { create(:conversation) }
  let(:details) do
    [{ 'name' => 'Admission number', 'value' => 'ABC/1234/2024' }, { 'name' => 'Course or unit', 'value' => 'COMP 101, Diploma' }]
  end

  def missing_after(content)
    create(:message, account: conversation.account, conversation: conversation, message_type: :incoming, content: content)
    described_class.new(conversation, details).missing
  end

  {
    'I am SCT/0042/2023 in MATH 204' => [],
    'i am sct-0042-2023, doing a diploma' => [],
    'My admission number: 77 and course or unit: law' => [],
    'SCT/0042/2023 has no marks' => ['Course or unit'],
    'I paid 500 for COMP 101' => ['Admission number'],
    'I paid 500 yesterday' => ['Admission number', 'Course or unit'],
    'Reference XSCT/0042/20231' => ['Admission number', 'Course or unit'],
    'My marks are missing' => ['Admission number', 'Course or unit']
  }.each do |content, missing|
    it "finds #{missing.presence || 'nothing'} missing in '#{content}'" do
      expect(missing_after(content)).to eq(missing)
    end
  end

  it 'looks at earlier messages and the email subject, but not at replies from the team' do
    conversation.update!(additional_attributes: { mail_subject: 'SCT/0042/2023' })
    create(:message, account: conversation.account, conversation: conversation, message_type: :outgoing, content: 'Is it COMP 101?')

    expect(missing_after('My marks are missing')).to eq(['Course or unit'])
    expect(missing_after('It is MATH 204')).to be_empty
    expect(missing_after('Any news?')).to be_empty
  end

  it 'uses details saved on the contact or conversation' do
    conversation.contact.update!(custom_attributes: { admission_number: '77' })
    conversation.update!(custom_attributes: { course_or_unit: 'Law' })

    expect(missing_after('My marks are missing')).to be_empty
  end
end
