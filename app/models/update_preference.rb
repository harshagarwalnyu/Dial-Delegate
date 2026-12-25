class UpdatePreference < ApplicationRecord
  belongs_to :user

  validates :recap_frequency, inclusion: { in: %w[off weekly] }
end
