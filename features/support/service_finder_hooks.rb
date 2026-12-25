Before do |scenario|
  if scenario.name == "User successfully searches for a company or service"
    BusinessContact.create!(
      business_name: "Netflix",
      category: "Netflix support",
      location: "New York, NY",
      phone_number: "18005854200"
    )

    BusinessContact.create!(
      business_name: "Netflix Customer Support",
      category: "Netflix support",
      location: "New York, NY",
      phone_number: "18005854201"
    )
  end
end
