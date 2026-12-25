module SubscriptionsHelper
  FEATURE_LABELS = {
    "live_transcription" => "Real-time call transcription",
    "follow_ups" => "Automated follow-ups",
    "calendar_sync" => "Calendar sync and integrations"
  }.freeze

  def monthly_price(amount)
    "#{number_to_currency(amount)} / month"
  end

  def long_date(date)
    date&.strftime("%B %-d, %Y")
  end

  def feature_label(feature)
    FEATURE_LABELS.fetch(feature, feature.humanize)
  end
end
