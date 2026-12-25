# Coverage settings shared by RSpec and Cucumber. Each suite calls
# SimpleCov.start in its helper; results merge into coverage/index.html.
SimpleCov.configure do
  load_profile "rails"
  enable_coverage :branch
end
