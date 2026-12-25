module CallRequestsHelper
  # "2026-11-20 14:05" -> "2:05 PM"
  def clock_time(time)
    time.strftime("%-l:%M %p")
  end
end
