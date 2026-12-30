class CreateKnowledgeDocuments < ActiveRecord::Migration[8.0]
  def change
    create_table :knowledge_documents do |t|
      t.references :account, null: false, index: false
      t.references :created_by
      t.string :title, null: false
      t.string :url, limit: 2048
      t.integer :status, null: false, default: 0
      t.string :failure_reason
      t.integer :sections_count, null: false, default: 0
      t.datetime :read_at

      t.timestamps
    end

    add_index :knowledge_documents, [:account_id, :url], unique: true
  end
end
