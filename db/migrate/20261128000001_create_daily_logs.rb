class CreateDailyLogs < ActiveRecord::Migration[8.1]
  def change
    create_table :daily_logs do |t|
      # The unique index below is the one-log-per-user-per-day guarantee and also serves lookups by user, which is why the reference has no index of its own.
      t.references :user, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.date :date, null: false
      t.text :yesterday, null: false, default: ""
      t.text :excited_about, null: false, default: ""
      t.text :plans, null: false, default: ""
      t.text :struggling_with, null: false, default: ""

      t.timestamps
    end

    add_index :daily_logs, %i[user_id date], unique: true
  end
end
