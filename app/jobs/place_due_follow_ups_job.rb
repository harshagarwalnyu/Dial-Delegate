class PlaceDueFollowUpsJob < ApplicationJob
  queue_as :default

  def perform
    FollowUp.place_due(Time.current)
  end
end
