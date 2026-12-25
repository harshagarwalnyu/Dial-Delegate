class PublishCallRecapJob < ApplicationJob
  queue_as :default

  def perform(user_id, week_start_date)
    preference = UpdatePreference.find_by(user_id: user_id)
    return unless preference&.recap_frequency == "weekly"

    week_start = Time.zone.parse(week_start_date).beginning_of_day
    week_end = week_start.advance(weeks: 1)

    finished_requests = Call.where(end_time: week_start...week_end)
                            .select(:call_request_id)
    titles = CallRequest.where(user_id: user_id, id: finished_requests)
                        .order(:id)
                        .pluck(:task_description)

    UserUpdate.create_or_find_by!(
      user_id: user_id,
      deduplication_key: "weekly-recap:#{week_start.to_date.iso8601}"
    ) do |update|
      update.title = "Weekly call recap"
      update.body = titles.join("\n")
    end
  end
end
