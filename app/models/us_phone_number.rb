# US phone numbers are stored in E.164 ("+18007526633") and shown as
# "(800) 752-6633", so the same number typed two ways is one number.
module UsPhoneNumber
  E164_FORMAT = /\A\+1(\d{3})(\d{3})(\d{4})\z/

  module_function

  # Returns the E.164 form, or the input unchanged when it is not a US number
  # (so validation can reject it).
  def normalize(value)
    digits = value.to_s.gsub(/\D/, "")
    digits = "1#{digits}" if digits.length == 10
    digits.length == 11 && digits.start_with?("1") ? "+#{digits}" : value.to_s.strip
  end

  def format(e164)
    match = e164.to_s.match(E164_FORMAT)
    match ? "(#{match[1]}) #{match[2]}-#{match[3]}" : e164
  end
end
