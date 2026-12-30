require 'rails_helper'

RSpec.describe KnowledgeDocument do
  let(:account) { create(:account) }

  it 'is read in the background after it is added' do
    expect { create(:knowledge_document) }.to have_enqueued_job(Knowledge::ReadDocumentJob)
  end

  it 'names a PDF after its file until it is read' do
    expect(create(:knowledge_document, :pdf).title).to eq('student handbook')
  end

  it 'needs either a page or a file' do
    expect(build(:knowledge_document, url: nil)).not_to be_valid
    expect(build(:knowledge_document, :pdf, url: 'https://example.com')).not_to be_valid
  end

  ['ftp://example.com/a', 'javascript:alert(1)', 'example.com', 'https://', 'https://user:pass@example.com', 'https://exa mple.com', ''].each do |url|
    it "does not accept #{url.inspect} as a page" do
      expect(build(:knowledge_document, url: url)).not_to be_valid
    end
  end

  it 'accepts a page once in each account' do
    page = create(:knowledge_document, account: account)

    expect(build(:knowledge_document, account: account, url: page.url)).not_to be_valid
    expect(build(:knowledge_document, url: page.url)).to be_valid
  end

  it 'accepts only PDF files, judged by their content' do
    document = build(:knowledge_document, :pdf)
    document.file.attach(io: StringIO.new('<html></html>'), filename: 'fees.pdf', content_type: 'application/pdf')

    expect(document).not_to be_valid
  end

  it 'does not accept large files' do
    stub_const('KnowledgeDocument::MAX_FILE_SIZE', 100)

    expect(build(:knowledge_document, :pdf)).not_to be_valid
  end

  it 'limits how many an account can add' do
    stub_const('KnowledgeDocument::MAX_PER_ACCOUNT', 1)
    document = create(:knowledge_document, account: account)

    expect(build(:knowledge_document, account: account)).not_to be_valid
    expect(document).to be_valid
  end
end
