require 'rails_helper'

RSpec.describe Knowledge::ReadDocumentJob do
  let(:account) { create(:account) }
  let(:page) { create(:knowledge_document, account: account) }
  let(:html) { '<h1>Campus life</h1><h2>Hostel rooms</h2><p>Rooms open in May.</p><p><b>Can I bring a bicycle?</b></p><p>Yes.</p>' }

  before { allow(Resolv).to receive(:getaddresses).and_return(['93.184.216.34']) }

  def stub_page(status: 200, body: html, type: 'text/html')
    stub_request(:get, page.url).to_return(status: status, body: body, headers: { 'Content-Type' => type })
  end

  def find(text)
    Knowledge::AnswerFinder.new(account: account, match: 'close').perform(text)
  end

  it 'answers from the sections of a website page, with a link to it' do
    stub_page
    described_class.perform_now(page)

    expect(page.reload).to have_attributes(title: 'Campus life', status: 'ready', sections_count: 2)
    expect(find('Do you have hostel rooms?')).to eq("Rooms open in May.\n\n[Campus life](#{page.url})")
    expect(find('Can I bring my bicycle?')).to eq("Yes.\n\n[Campus life](#{page.url})")
  end

  it 'answers from the sections of a PDF' do
    document = create(:knowledge_document, :pdf, account: account)
    described_class.perform_now(document)

    expect(document.reload).to have_attributes(status: 'ready', sections_count: 4)
    expect(find('How much are the hostel fees?')).to eq("A shared room costs KES 12,000 each semester.\nPay before the first day of the semester.")
    expect(find('How can I replace my lost student card?')).to eq('Visit the registry with your ID and pay KES 500.')
  end

  it 'reads a PDF that is behind a web address' do
    stub_page(body: Rails.root.join('spec/assets/student_handbook.pdf').binread, type: 'application/pdf')
    described_class.perform_now(page)

    expect(page.reload).to have_attributes(status: 'ready', sections_count: 4)
  end

  it 'replaces the previous text when a page is read again' do
    stub_page
    described_class.perform_now(page)
    stub_page(body: html.sub('May', 'June'))
    described_class.perform_now(page)

    expect(find('Do you have hostel rooms?')).to start_with('Rooms open in June.')
  end

  it 'stops answering from a page that is gone, and starts again when it is back' do
    stub_page
    described_class.perform_now(page)
    stub_page(status: 404)
    described_class.perform_now(page)

    expect(page.reload).to have_attributes(status: 'failed', failure_reason: 'unreachable')
    expect(find('Do you have hostel rooms?')).to be_nil

    stub_page
    described_class.perform_now(page)
    expect(page.reload).to have_attributes(status: 'ready', failure_reason: nil)
    expect(find('Do you have hostel rooms?')).to be_present
  end

  it 'explains why something could not be read' do
    stub_page(type: 'image/png')
    described_class.perform_now(page)
    expect(page.reload.failure_reason).to eq('unsupported')

    stub_page(body: '<div id="app"></div>')
    described_class.perform_now(page)
    expect(page.reload.failure_reason).to eq('no_text')
  end

  it 'does not open addresses inside the network' do
    allow(Resolv).to receive(:getaddresses).and_return(['10.0.0.5'])
    described_class.perform_now(page)

    expect(page.reload.failure_reason).to eq('unreachable')
  end

  it 'does not send a long part of a PDF unfinished' do
    document = create(:knowledge_document, :pdf, account: account)
    KnowledgePassage.replace_for(document, [{ phrase: 'Exam rules', content: 'Be early. ' * 200 }])

    expect(find('What are the exam rules?')).to be_nil
  end
end
