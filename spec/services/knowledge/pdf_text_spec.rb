require 'rails_helper'

RSpec.describe Knowledge::PdfText do
  def text_of(name)
    described_class.new(Rails.root.join('spec/assets', name).to_s).perform
  end

  it 'marks headings and keeps the lines of a table together' do
    expect(text_of('student_handbook.pdf')).to eq(<<~MARKDOWN.strip)
      ## Student Handbook

      This handbook explains how the college works.

      ## Hostel fees

      A shared room costs KES 12,000 each semester.
      Pay before the first day of the semester.

      ## How do I replace a lost student card?

      Visit the registry with your ID and pay KES 500.

      ## Library hours

      Monday to Friday 8 am to 9 pm
      Saturday 9 am to 1 pm
    MARKDOWN
  end

  it 'finds nothing in a PDF without text' do
    expect(text_of('no_text.pdf')).to eq('')
  end

  it 'reports a file that is not a readable PDF' do
    expect { text_of('sample.png') }.to raise_error(Knowledge::UnreadableError) { |error| expect(error.reason).to eq('unreadable') }
  end
end
