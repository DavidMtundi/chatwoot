class CreateWorkflows < ActiveRecord::Migration[8.0]
  def change
    create_table :workflows do |t|
      t.references :account, null: false, index: false
      t.string :name, null: false
      t.text :description
      t.string :event_name, null: false
      t.boolean :active, null: false, default: false
      t.jsonb :definition, null: false, default: {}

      t.timestamps
    end

    add_index :workflows, [:account_id, :event_name]
  end
end
