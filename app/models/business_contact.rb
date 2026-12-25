# A business in the shared directory that the agent calls (feature 12).
class BusinessContact < ApplicationRecord
  include Auditable

  has_many :calls
  has_many :call_requests, foreign_key: :business_id

  normalizes :phone_number, with: ->(value) { UsPhoneNumber.normalize(value) }

  validates :business_name, :category, :phone_number, presence: true
  validates :phone_number, format: { with: UsPhoneNumber::E164_FORMAT, message: "is not a valid US phone number" },
                           allow_blank: true
  validate :phone_number_not_used_by_another_business, if: -> { phone_number.present? && !archived? }

  scope :active, -> { where(archived_at: nil) }

  # Service Finder (feature 1). Archived businesses are no longer in the
  # directory, so they are never offered for a new call.
  def self.search(company, location)
    terms = company.to_s.split
    return none if terms.empty?

    businesses = terms.map do |term|
      pattern = "%#{sanitize_sql_like(term)}%"

      arel_table[:business_name].matches(pattern)
        .or(arel_table[:category].matches(pattern))
    end.reduce(:and)

    results = active.where(businesses)

    location_terms = location.to_s.split(",").map(&:strip).reject(&:blank?)

    if location_terms.any?
      location_conditions = location_terms.map do |term|
        pattern = "%#{sanitize_sql_like(term)}%"
        arel_table[:location].matches(pattern)
      end.reduce(:and)

      results = results.where(location_conditions)
    end

    results
  end

  def formatted_phone_number
    UsPhoneNumber.format(phone_number)
  end

  def archived?
    archived_at.present?
  end

  def call_history?
    calls.exists? || call_requests.exists?
  end

  # Deletes the business, or archives it when calls still point at it so
  # call history keeps its business. Returns :deleted or :archived.
  #
  # Archiving only sets archived_at, so it skips validations: a business
  # added before the directory required a phone number and category can
  # still be archived. Creating or editing a business is still validated,
  # and the audit log still records the archive.
  def remove!
    if call_history?
      self.archived_at = Time.current
      save!(validate: false)
      :archived
    else
      destroy!
      :deleted
    end
  end

  private

  def phone_number_not_used_by_another_business
    existing = BusinessContact.active.where(phone_number: phone_number).where.not(id: id).first
    errors.add(:phone_number, "is already used by #{existing.business_name}") if existing
  end
end
