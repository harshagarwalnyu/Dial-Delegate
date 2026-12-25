# Demo data for local use. Run it as often as you like; it never adds duplicates.
# The accounts have public passwords, so it refuses to run in production.
abort "Demo data is not for production" if Rails.env.production?

demo_password = "demo-password"
demo_user = lambda do |first_name, role: "user", tier: "free"|
  User.find_or_create_by!(email: "#{first_name.downcase}@example.com") do |user|
    user.assign_attributes(first_name: first_name, last_name: "Demo", role: role,
                           subscription_tier: tier, password: demo_password)
  end
end

demo_user.call("Ada", role: "admin")
demo_user.call("Eli", role: "employee")
demo_user.call("Fay")
pro = demo_user.call("Pat", tier: "pro")
# It has no Stripe id, so Cancel and Resume change only this row.
Subscription.find_or_create_by!(user: pro) do |subscription|
  subscription.assign_attributes(plan_tier: "pro", status: "active", price: Plan.find("pro").price,
                                 renewal_date: 1.month.from_now.to_date)
end
UpdatePreference.find_or_create_by!(user: pro) do |preference|
  preference.assign_attributes(completed_calls: true, failed_calls: true, recap_frequency: "weekly")
end

# The last four digits pick the simulated outcome (see CallProviders::Simulated).
businesses = {
  "Hudson Fitness" => [ "Gym", "+12125550100", "New York, NY" ],
  "Bright Smile Dental" => [ "Dentist", "+12125550101", "New York, NY" ],
  "Metro Internet" => [ "Internet provider", "+17185550102", "Brooklyn, NY" ],
  "Parcel Express" => [ "Delivery", "+17185550103", "Queens, NY" ],
  "Streamly" => [ "Streaming", "+16465550110", "New York, NY" ]
}.to_h do |name, (category, phone, location)|
  business = BusinessContact.find_or_create_by!(business_name: name) do |contact|
    contact.assign_attributes(category: category, phone_number: phone, location: location)
  end
  [ name, business ]
end

[
  [ "Cancel my gym membership", "Hudson Fitness", "Cancel the membership at the end of the month", "Member 40213" ],
  [ "Book a dental cleaning", "Bright Smile Dental", "Book a cleaning next week, mornings only", "Patient Pat Demo" ],
  [ "Ask why my internet bill went up", "Metro Internet", "Ask for the reason and request the old price", "Account 8841" ]
].each do |task, name, interpreted, details|
  next if pro.call_requests.exists?(task_description: task)

  request = pro.call_requests.create!(task_description: task, business: businesses.fetch(name), provider_name: name,
                                      interpreted_task: interpreted, subscription_details: details,
                                      confirmed_at: Time.current)
  UsageRecorder.record_call_request(request)
  CallAgent.start(request, provider: CallProviders::Simulated.new(line_delay: 0))
end

# Left unconfirmed, so there is a call to start by hand.
unless pro.call_requests.exists?(task_description: "Cancel my Streamly Premium plan")
  request = pro.call_requests.create!(task_description: "Cancel my Streamly Premium plan", business: businesses.fetch("Streamly"))
  UsageRecorder.record_call_request(request)
end

puts "Demo accounts: ada (admin), eli (employee), pat (Pro), fay (Free) @example.com, password: #{demo_password}"
