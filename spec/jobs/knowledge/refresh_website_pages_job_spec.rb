require 'rails_helper'

RSpec.describe Knowledge::RefreshWebsitePagesJob do
  it 'reads website pages again, but not files' do
    page = create(:knowledge_document)
    file = create(:knowledge_document, :pdf)
    clear_enqueued_jobs

    described_class.perform_now

    expect(Knowledge::ReadDocumentJob).to have_been_enqueued.with(page)
    expect(Knowledge::ReadDocumentJob).not_to have_been_enqueued.with(file)
  end
end
