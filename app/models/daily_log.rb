# One row per user per day, holding the answers to the four daily prompts.
class DailyLog < ApplicationRecord
  belongs_to :user

  ANSWERS = %i[yesterday excited_about plans struggling_with].freeze

  # The answer columns do not allow null, so a JSON null becomes "". Otherwise the text is
  # kept exactly as typed, with no stripping, so the web's box and the stored text always agree.
  normalizes(*ANSWERS, with: ->(value) { value.to_s }, apply_to_nil: true)

  # No uniqueness validation: the unique index is the guarantee.
  validates :date, presence: true

  # A generous cap: about 1,500 words per answer, far beyond the paragraph a prompt asks for.
  # It bounds the row and the request body.
  validates(*ANSWERS, length: { maximum: 10_000 })
end
