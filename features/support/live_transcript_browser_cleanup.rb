After("@live_transcript_browser and @javascript") do
  Capybara.current_session.driver.quit
end
