class CreateWorkflowRuns < ActiveRecord::Migration[8.0]
  def change
    create_table :workflow_runs do |t|
      t.references :account, null: false
      t.references :workflow, null: false, index: false
      t.references :conversation, null: false
      t.references :message, index: false
      t.string :event_key, null: false
      t.integer :status, null: false, default: 0
      t.jsonb :definition, null: false, default: {}
      t.string :current_step_id
      t.datetime :resume_at
      t.jsonb :log, null: false, default: []

      t.timestamps
    end

    add_index :workflow_runs, [:workflow_id, :conversation_id, :event_key], unique: true, name: 'uniq_workflow_run_event'
    add_index :workflow_runs, [:workflow_id, :created_at]
    add_index :workflow_runs, [:status, :resume_at]
    add_index :workflow_runs, [:status, :updated_at]
  end
end
