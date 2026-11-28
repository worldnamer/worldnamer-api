FactoryBot.define do
  factory :done_log_entry do
    user
    date { Date.new(2026, 11, 28) }
    sequence(:text) { |n| "Line #{n}" }
  end
end
