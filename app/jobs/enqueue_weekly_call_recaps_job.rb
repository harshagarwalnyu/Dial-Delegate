class EnqueueWeeklyCallRecapsJob < ApplicationJob
  queue_as :default

  def perform
    week_start = Date.current.beginning_of_week(:monday).prev_week(:monday).iso8601

    UpdatePreference.where(recap_frequency: "weekly").find_each do |preference|
      PublishCallRecapJob.perform_later(preference.user_id, week_start)
    end
  end
end
