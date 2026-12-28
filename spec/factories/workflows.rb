FactoryBot.define do
  factory :workflow do
    account
    name { 'Fees enquiries' }
    event_name { 'message_created' }
    active { true }
    definition do
      {
        start: 'note',
        steps: [{ id: 'note', type: 'action', action_name: 'add_private_note', action_params: ['Checked by workflow'] }]
      }
    end
  end

  factory :workflow_run do
    workflow
    account { workflow.account }
    conversation { association(:conversation, account: account) }
    sequence(:event_key) { |n| "event:#{n}" }
    definition { workflow.definition }
    current_step_id { workflow.definition['start'] }
  end
end
