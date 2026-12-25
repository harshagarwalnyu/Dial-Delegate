class RunCallJob < ApplicationJob
  queue_as :default

  def perform(call)
    CallAgent.new(call).run
  end
end
