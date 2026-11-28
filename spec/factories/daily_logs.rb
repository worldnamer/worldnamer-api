FactoryBot.define do
  factory :daily_log do
    user
    sequence(:date) { |n| Date.new(2026, 1, 1) + n }
  end
end
