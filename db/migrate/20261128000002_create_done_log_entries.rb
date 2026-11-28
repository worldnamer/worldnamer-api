class CreateDoneLogEntries < ActiveRecord::Migration[8.1]
  def change
    create_table :done_log_entries do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.date :date, null: false
      t.string :text, limit: 200, null: false, default: ""

      t.timestamps
    end

    add_index :done_log_entries, %i[user_id date]
  end
end
