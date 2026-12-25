module BusinessContactsHelper
  # Average hold time is stored in seconds and shown in whole minutes.
  def hold_time(business_contact)
    "#{(business_contact.avg_hold_time / 60.0).round} min" if business_contact.avg_hold_time
  end

  def last_called_on(business_contact)
    business_contact.last_called_at&.strftime("%B %-d, %Y")
  end

  # Pages load no JavaScript framework, so the Delete form asks with a plain
  # confirm(). to_json keeps quotes in a business name inside the string.
  def confirm_removal_of(business_contact)
    "return confirm(#{"Remove #{business_contact.business_name} from the business directory?".to_json})"
  end
end
