require 'rails_helper'

RSpec.describe 'Knowledge answers API', type: :request do
  let(:account) { create(:account) }
  let(:headers) { create(:user, account: account, role: :administrator).create_new_auth_token }
  let(:path) { "/api/v1/accounts/#{account.id}/knowledge_answers" }

  it 'is only open to administrators' do
    get path, as: :json
    expect(response).to have_http_status(:unauthorized)

    agent_headers = create(:user, account: account, role: :agent).create_new_auth_token
    get path, headers: agent_headers, as: :json
    expect(response).to have_http_status(:unauthorized)
    post path, headers: agent_headers, params: { question: 'Fees?', answer: '500' }, as: :json
    expect(response).to have_http_status(:unauthorized)
  end

  it 'creates, lists, updates and deletes answers' do
    post path, headers: headers, params: { question: 'What are the fees?', variations: ['How much?'], answer: '500' }, as: :json
    expect(response.parsed_body).to include('question' => 'What are the fees?', 'variations' => ['How much?'], 'answer' => '500')
    id = response.parsed_body['id']

    get path, headers: headers, as: :json
    expect(response.parsed_body['payload'].pluck('id')).to eq([id])

    patch "#{path}/#{id}", headers: headers, params: { answer: '600', variations: [] }, as: :json
    expect(response.parsed_body).to include('answer' => '600', 'variations' => [])

    delete "#{path}/#{id}", headers: headers, as: :json
    expect(account.knowledge_answers.count).to eq(0)
  end

  it 'rejects an incomplete answer and hides answers of other accounts' do
    post path, headers: headers, params: { question: 'What are the fees?' }, as: :json
    expect(response).to have_http_status(:unprocessable_entity)

    delete "#{path}/#{create(:knowledge_answer).id}", headers: headers, as: :json
    expect(response).to have_http_status(:not_found)
  end

  it 'shows what a customer would be sent' do
    create(:knowledge_answer, account: account, question: 'What are the fees?', answer: '500')

    post "#{path}/search", headers: headers, params: { text: 'How much are the fees?' }, as: :json
    expect(response.parsed_body).to eq('answer' => '500', 'notes' => [])
    post "#{path}/search", headers: headers, params: { text: 'Do you have a library?' }, as: :json
    expect(response.parsed_body).to eq('answer' => nil, 'notes' => [])
  end

  it 'shows matching private notes apart from the answer' do
    author = create(:user, account: account)
    note = create(:message, account: account, private: true, message_type: :outgoing, sender: author, content: 'The library opens at 8 am')

    post "#{path}/search", headers: headers, params: { text: 'When does the library open?' }, as: :json

    expect(response.parsed_body).to eq(
      'answer' => nil,
      'notes' => [{ 'id' => note.id, 'content' => note.content, 'author' => author.name, 'conversation_id' => note.conversation.display_id }]
    )
  end
end
