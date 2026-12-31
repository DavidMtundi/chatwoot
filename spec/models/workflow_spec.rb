require 'rails_helper'

RSpec.describe Workflow do
  let(:account) { create(:account) }
  let(:action) { { 'id' => 'a', 'type' => 'action', 'action_name' => 'resolve_conversation' } }

  def workflow_with(*steps, start: steps.first['id'])
    build(:workflow, account: account, definition: { 'start' => start, 'steps' => steps })
  end

  it 'accepts a branching definition whose branches join again' do
    condition = { 'id' => 'c', 'type' => 'condition', 'yes' => 'w', 'no' => 'a',
                  'conditions' => [
                    { 'attribute_key' => 'content', 'filter_operator' => 'contains', 'values' => ['fees'], 'query_operator' => 'or' },
                    { 'attribute_key' => 'mail_subject', 'filter_operator' => 'contains', 'values' => ['fees'], 'query_operator' => nil }
                  ] }
    wait = { 'id' => 'w', 'type' => 'wait', 'minutes' => 10, 'next' => 'a' }

    expect(workflow_with(condition, wait, action)).to be_valid
  end

  it 'rejects definitions that loop back' do
    wait = { 'id' => 'w', 'type' => 'wait', 'minutes' => 10, 'next' => 'a' }

    expect(workflow_with(action.merge('next' => 'w'), wait)).not_to be_valid
  end

  it 'rejects broken graphs and unknown steps' do
    expect(workflow_with(action.merge('next' => 'missing'))).not_to be_valid
    expect(workflow_with(action, start: 'missing')).not_to be_valid
    expect(workflow_with(action, action)).not_to be_valid
    expect(workflow_with({ 'id' => 'x', 'type' => 'unknown' })).not_to be_valid
    expect(build(:workflow, account: account, definition: { 'steps' => 'text' })).not_to be_valid
  end

  it 'rejects more steps than the limit' do
    steps = Array.new(WorkflowDefinitionValidator::MAX_STEPS + 1) { |index| action.merge('id' => index.to_s) }

    expect(workflow_with(*steps)).not_to be_valid
  end

  it 'rejects unknown and incomplete actions' do
    expect(workflow_with(action.merge('action_name' => 'destroy'))).not_to be_valid
    expect(workflow_with(action.merge('action_name' => 'send_message', 'action_params' => ['']))).not_to be_valid
    expect(workflow_with(action.merge('action_name' => 'send_webhook_event', 'action_params' => ['file:///etc/passwd']))).not_to be_valid
  end

  it 'rejects conditions that could reach the query unchecked' do
    valid = { 'attribute_key' => 'content', 'filter_operator' => 'contains', 'values' => ['fees'], 'query_operator' => nil }
    condition = ->(*conditions) { workflow_with({ 'id' => 'c', 'type' => 'condition', 'conditions' => conditions }) }

    expect(condition.call(valid)).to be_valid
    expect(condition.call(valid.merge('attribute_key' => 'id; DROP TABLE messages'))).not_to be_valid
    expect(condition.call(valid.merge('query_operator' => 'OR 1=1 --'), valid)).not_to be_valid
    expect(condition.call(valid.merge('filter_operator' => 'attribute_changed'))).not_to be_valid
    expect(condition.call(valid, valid)).not_to be_valid
  end

  it 'rejects incomplete and unsafe API calls' do
    valid = { 'id' => 'c', 'type' => 'api_call', 'method' => 'POST', 'url' => 'https://example.com/orders/{{contact.email}}',
              'headers' => [{ 'name' => 'X-Api-Key', 'value' => 'test-key' }], 'data' => 'fields',
              'fields' => [{ 'name' => 'text', 'value' => '{{message.content}}' }] }

    expect(workflow_with(valid)).to be_valid
    [
      { 'method' => 'TRACE' }, { 'data' => 'everything' }, { 'url' => 'file:///etc/passwd' }, { 'url' => 'https://{{message.content}}/orders' },
      { 'headers' => [{ 'name' => 'X-Api-Key', 'value' => "a\r\nHost: b" }] }, { 'headers' => [{ 'name' => 'X Key', 'value' => 'a' }] },
      { 'headers' => nil }, { 'fields' => [{ 'name' => '', 'value' => 'a' }] }, { 'fields' => [{ 'name' => 'a', 'value' => '{{message.content' }] }
    ].each { |change| expect(workflow_with(valid.merge(change))).not_to be_valid, "accepted #{change}" }
  end

  it 'only accepts details checks with a name and an example for every detail' do
    step = { 'id' => 'd', 'type' => 'details', 'details' => [{ 'name' => 'Course', 'value' => 'COMP 101, Diploma' }] }

    expect(workflow_with(step)).to be_valid
    [nil, [], [{ 'name' => '', 'value' => 'BSc' }], [{ 'name' => 'Course', 'value' => ' , ' }], [{ 'name' => 'Course' }]].each do |details|
      expect(workflow_with(step.merge('details' => details))).not_to be_valid, "accepted #{details}"
    end
  end

  it 'only accepts AI sorting with labels and AI drafts with short instructions' do
    sort = { 'id' => 's', 'type' => 'ai_sort', 'categories' => [{ 'name' => 'fees', 'value' => 'Prices' }] }
    draft = { 'id' => 'd', 'type' => 'ai_draft', 'guidance' => 'Be brief' }

    expect(workflow_with(sort)).to be_valid
    expect(workflow_with(draft)).to be_valid
    [nil, [], [{ 'name' => '' }], [{ 'name' => 'a', 'value' => 'b' * 501 }], [{ 'name' => 'a' }] * 11].each do |categories|
      expect(workflow_with(sort.merge('categories' => categories))).not_to be_valid, "accepted #{categories}"
    end
    expect(workflow_with(draft.merge('guidance' => 'a' * 1001))).not_to be_valid
  end

  it 'only accepts answer checks with a known match setting' do
    step = { 'id' => 'a', 'type' => 'answer', 'match' => 'similar' }

    expect(workflow_with(step)).to be_valid
    expect(workflow_with(step.merge('match' => 'any'))).not_to be_valid
    expect(workflow_with(step.except('match'))).not_to be_valid
  end

  it 'cancels waiting runs when it is turned off' do
    workflow = create(:workflow, account: account)
    waiting = create(:workflow_run, workflow: workflow, status: :waiting, resume_at: 1.hour.from_now)
    completed = create(:workflow_run, workflow: workflow, status: :completed)

    workflow.update!(active: false)

    expect(waiting.reload).to be_cancelled
    expect(completed.reload).to be_completed
  end
end
