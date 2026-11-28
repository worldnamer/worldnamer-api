require "rails_helper"

RSpec.describe DoneLogEntry, type: :model do
  it "deletes a user's lines when the user is destroyed" do
    user = create(:user)
    user.done_log_entries.create!(date: Date.new(2026, 11, 28), text: "Shipped it")

    user.destroy!

    expect(DoneLogEntry.where(user_id: user.id)).to be_empty
  end

  it "strips spaces at the start and end of the text and stores nil as an empty string" do
    expect(build(:done_log_entry, text: "  Milk  ").text).to eq("Milk")
    expect(build(:done_log_entry, text: nil).text).to eq("")
  end

  it "is invalid when the text is blank, with the message Text can't be blank" do
    [ "", "   " ].each do |text|
      entry = build(:done_log_entry, text:)

      expect(entry).not_to be_valid
      expect(entry.errors.full_messages).to eq([ "Text can't be blank" ])
    end
  end

  it "is invalid without a date" do
    entry = build(:done_log_entry, date: nil)

    expect(entry).not_to be_valid
    expect(entry.errors.full_messages).to include("Date can't be blank")
  end

  it "accepts 200 characters and refuses 201 with the length message" do
    expect(build(:done_log_entry, text: "a" * 200)).to be_valid

    entry = build(:done_log_entry, text: "a" * 201)

    expect(entry).not_to be_valid
    expect(entry.errors.full_messages).to eq([ "Text is too long (maximum is 200 characters)" ])
  end

  it "refuses a line break inside the text with the message Text can't have a line break" do
    entry = build(:done_log_entry, text: "Milk\nBread")

    expect(entry).not_to be_valid
    expect(entry.errors.full_messages).to eq([ "Text can't have a line break" ])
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
