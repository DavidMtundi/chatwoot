require 'rails_helper'

RSpec.describe 'Knowledge documents API', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:url) { "/api/v1/accounts/#{account.id}/knowledge_documents" }
  let(:headers) { admin.create_new_auth_token }

  it 'is only for administrators' do
    document = create(:knowledge_document, account: account)
    agent_headers = agent.create_new_auth_token

    get url, headers: agent_headers, as: :json
    expect(response).to have_http_status(:unauthorized)
    post url, params: { url: 'https://example.com' }, headers: agent_headers, as: :json
    expect(response).to have_http_status(:unauthorized)
    post "#{url}/#{document.id}/sync", headers: agent_headers, as: :json
    expect(response).to have_http_status(:unauthorized)
    delete "#{url}/#{document.id}", headers: agent_headers, as: :json
    expect(response).to have_http_status(:unauthorized)
  end

  it 'lists the documents of the account' do
    create(:knowledge_document)
    create(:knowledge_document, account: account, title: 'Fees')
    create(:knowledge_document, :pdf, account: account)

    get url, headers: headers, as: :json

    expect(response.parsed_body['payload'].pluck('title', 'file_name')).to eq([['Fees', nil], ['student handbook', 'student_handbook.pdf']])
  end

  it 'adds a website page' do
    post url, params: { url: 'https://example.com/fees' }, headers: headers, as: :json

    expect(response).to have_http_status(:success)
    expect(response.parsed_body).to include('url' => 'https://example.com/fees', 'status' => 'pending')
    expect(account.knowledge_documents.first.created_by).to eq(admin)
  end

  it 'adds a PDF' do
    post url, params: { file: fixture_file_upload(Rails.root.join('spec/assets/student_handbook.pdf'), 'application/pdf') }, headers: headers

    expect(response).to have_http_status(:success)
    expect(response.parsed_body['file_name']).to eq('student_handbook.pdf')
  end

  it 'refuses anything else' do
    post url, params: { url: 'not a page' }, headers: headers, as: :json
    expect(response).to have_http_status(:unprocessable_entity)

    post url, params: { file: fixture_file_upload(Rails.root.join('spec/assets/sample.png'), 'application/pdf') }, headers: headers
    expect(response).to have_http_status(:unprocessable_entity)
  end

  it 'reads a document again' do
    document = create(:knowledge_document, account: account, status: :failed, failure_reason: 'unreachable')

    expect { post "#{url}/#{document.id}/sync", headers: headers, as: :json }.to have_enqueued_job(Knowledge::ReadDocumentJob).with(document)
    expect(response.parsed_body['status']).to eq('pending')
  end

  it 'deletes a document with its text' do
    document = create(:knowledge_document, account: account)
    KnowledgePassage.replace_for(document, [{ phrase: 'Fees', content: 'Text' }])

    delete "#{url}/#{document.id}", headers: headers, as: :json

    expect(response).to have_http_status(:success)
    expect(KnowledgePassage.where(source_type: 'KnowledgeDocument')).to be_empty
  end

  it 'does not touch documents of another account' do
    delete "#{url}/#{create(:knowledge_document).id}", headers: headers, as: :json

    expect(response).to have_http_status(:not_found)
  end
end
