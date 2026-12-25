class CallFlag < ApplicationRecord
  CATEGORIES = [
    "Wrong information given",
    "Misunderstood the task",
    "Called the wrong business",
    "Rude or unclear speech"
  ].freeze

  belongs_to :call
  belongs_to :flagged_by, class_name: "User"

  validates :category, presence: true
  validates :category, inclusion: { in: CATEGORIES }, allow_blank: true
end
