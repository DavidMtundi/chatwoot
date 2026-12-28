require 'rails_helper'

RSpec.describe 'Workflows API', type: :request do
  let(:account) { create(:account) }
  let(:headers) { create(:user, account: account, role: :administrator).create_new_auth_token }
  let(:workflow) { create(:workflow, account: account) }
  let(:base_url) { "/api/v1/accounts/#{account.id}/workflows" }

  it 'is limited to administrators' do
    agent_headers = create(:user, account: account, role: :agent).create_new_auth_token

    get base_url, headers: agent_headers, as: :json
    expect(response).to have_http_status(:unauthorized)

    get "#{base_url}/#{workflow.id}/runs", headers: agent_headers, as: :json
    expect(response).to have_http_status(:unauthorized)
  end

  it 'does not reach workflows of another account' do
    get "#{base_url}/#{create(:workflow).id}", headers: headers, as: :json

    expect(response).to have_http_status(:not_found)
  end

  it 'creates, updates, clones and deletes workflows' do
    post base_url, params: { name: 'New', event_name: 'message_created', definition: workflow.definition }, headers: headers, as: :json
    expect(response).to have_http_status(:success)
    created = account.workflows.find(response.parsed_body['id'])
    expect(created).to have_attributes(name: 'New', active: false, definition: workflow.definition)

    patch "#{base_url}/#{created.id}", params: { active: true }, headers: headers, as: :json
    expect(response.parsed_body['active']).to be(true)

    post "#{base_url}/#{created.id}/clone", headers: headers, as: :json
    expect(response.parsed_body).to include('name' => 'New', 'active' => false)

    delete "#{base_url}/#{created.id}", headers: headers, as: :json
    expect(account.workflows.exists?(created.id)).to be(false)
  end

  it 'rejects invalid definitions' do
    post base_url, params: { name: 'New', event_name: 'message_created', definition: { start: 'x', steps: [] } }, headers: headers, as: :json

    expect(response).to have_http_status(:unprocessable_entity)
  end

  it 'tests an unsaved workflow without changing the conversation' do
    conversation = create(:conversation, account: account)
    create(:message, account: account, conversation: conversation, message_type: :incoming, content: 'fees')
    definition = {
      start: 'check',
      steps: [
        { id: 'check', type: 'condition', yes: 'wait',
          conditions: [{ attribute_key: 'content', filter_operator: 'contains', values: ['fees'], query_operator: nil }] },
        { id: 'wait', type: 'wait', minutes: 5, next: 'reply' },
        { id: 'reply', type: 'action', action_name: 'send_message', action_params: ['Hi'] }
      ]
    }

    expect do
      post "#{base_url}/test", params: { event_name: 'message_created', definition: definition, conversation_id: conversation.display_id },
                               headers: headers, as: :json
    end.not_to change(Message, :count)

    expect(response.parsed_body['payload'].pluck('outcome')).to eq(%w[yes would_wait would_run])
    expect(WorkflowRun.count + Workflow.count).to eq(0)
  end

  it 'lists the run history, newest first' do
    older = create(:workflow_run, workflow: workflow, created_at: 1.day.ago)
    newer = create(:workflow_run, workflow: workflow)

    get "#{base_url}/#{workflow.id}/runs", headers: headers, as: :json

    expect(response.parsed_body['payload'].pluck('id')).to eq([newer.id, older.id])
    expect(response.parsed_body['payload'].first['conversation_id']).to eq(newer.conversation.display_id)
  end
end
