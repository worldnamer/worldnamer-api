class DoneLogEntry < ApplicationRecord
  belongs_to :user

  # Every line belongs to a real day, so a line without one is rejected.
  validates :date, presence: true

  # A line with only spaces in it says nothing about the day, so it is rejected.
  validates :text, presence: true
  validates :text, length: { maximum: 200 }

  # The one-line box cannot send a line break, but the API holds the rule too.
  validates :text, format: { without: /[\r\n]/, message: "can't have a line break" }

  # Runs on assignment and in finders, so " Milk " is stored as "Milk" and nil as "".
  normalizes :text, with: ->(text) { text.to_s.strip }, apply_to_nil: true

  # A day's lines come oldest first and a new line lands last.
  scope :for_date, ->(date) { where(date: date).order(:id) }
end
