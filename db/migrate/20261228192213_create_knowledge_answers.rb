class CreateKnowledgeAnswers < ActiveRecord::Migration[8.0]
  def change
    create_table :knowledge_answers do |t|
      t.references :account, null: false, index: false
      t.references :created_by
      t.string :question, null: false
      t.string :variations, array: true, null: false, default: []
      t.text :answer, null: false

      t.timestamps
    end

    add_index :knowledge_answers, [:account_id, :question], unique: true
  end
end
