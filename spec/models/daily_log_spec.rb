require "rails_helper"

RSpec.describe DailyLog do
  it "keeps one daily log per user per day" do
    user = create(:user)
    day = Date.new(2026, 11, 28)

    create(:daily_log, user: user, date: day)
    expect(create(:daily_log, user: create(:user), date: day)).to be_persisted

    expect {
      create(:daily_log, user: user, date: day)
    }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it "stores a missing answer as an empty string" do
    DailyLog::ANSWERS.each do |answer|
      expect(build(:daily_log, answer => nil)[answer]).to eq("")
    end

    expect(build(:daily_log, yesterday: "  kept as typed \n").yesterday).to eq("  kept as typed \n")
  end

  it "is invalid when an answer is longer than 10000 characters" do
    DailyLog::ANSWERS.each do |answer|
      expect(build(:daily_log, answer => "a" * 10_000)).to be_valid
      expect(build(:daily_log, answer => "a" * 10_001)).not_to be_valid
    end
  end

  it "deletes a user's daily logs when the user is destroyed" do
    user = create(:user)
    user.daily_logs.create!(date: Date.new(2026, 11, 28))

    user.destroy!

    expect(DailyLog.where(user_id: user.id)).to be_empty
  end
end
