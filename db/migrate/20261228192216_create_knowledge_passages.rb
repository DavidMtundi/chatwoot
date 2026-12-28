class CreateKnowledgePassages < ActiveRecord::Migration[8.0]
  def change
    create_table :knowledge_passages do |t|
      t.references :account, null: false
      t.references :source, polymorphic: true, null: false
      t.string :phrase, null: false
      t.text :content, null: false
      t.string :terms, array: true, null: false, default: []

      t.timestamps
    end

    add_index :knowledge_passages, :terms, using: :gin
  end
end
