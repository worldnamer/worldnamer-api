require "rails_helper"

RSpec.describe DoneLogEntry, type: :model do
  it "deletes a user's lines when the user is destroyed" do
    user = create(:user)
    user.done_log_entries.create!(date: Date.new(2026, 11, 28), text: "Shipped it")

    user.destroy!

    expect(DoneLogEntry.where(user_id: user.id)).to be_empty
  end

  describe "table done_log_entries" do
    let(:connection) { ActiveRecord::Base.connection }
    let(:columns) { connection.columns(:done_log_entries).index_by(&:name) }

    it "requires user, date and text, limits text to 200 characters, indexes the user and day, and cascades from users" do
      expect(columns["user_id"].null).to be(false)
      expect(columns["date"].null).to be(false)
      expect(columns["text"].null).to be(false)
      expect(columns["text"].limit).to eq(200)

      expect(connection.index_exists?(:done_log_entries, %i[user_id date])).to be(true)

      foreign_key = connection.foreign_keys(:done_log_entries).find { |fk| fk.to_table == "users" }
      expect(foreign_key).to be_present
      expect(foreign_key.on_delete).to eq(:cascade)
    end
  end
end
