module CallProviders
  # Stands in for a telephony provider: it "phones" the business and yields the
  # conversation line by line. No real call is made.
  #
  # Like Stripe's test cards, the last four digits of the number pick the
  # outcome, so every path of the app can be tried by hand.
  class Simulated
    OUTCOMES = { "0101" => "no_answer", "0102" => "voicemail", "0103" => "failed" }.freeze

    def initialize(line_delay: Rails.application.config.x.call_line_delay.to_f)
      @line_delay = line_delay
    end

    # Yields speaker and text for each line, and returns the outcome_status.
    def converse(call)
      outcome = OUTCOMES.fetch(call.phone_number_dialed.to_s.last(4), "connected")
      script(call, outcome).each do |speaker, text|
        sleep @line_delay
        yield speaker, text
      end
      outcome
    end

    private

    def script(call, outcome)
      request = call.call_request
      case outcome
      when "connected"
        [
          [ "Business", "Thanks for calling #{call.callee}. How can I help?" ],
          [ "Agent", "Hi, I'm an AI assistant calling for #{request.user.full_name}." ],
          [ "Agent", "The request is: #{request.interpreted_task}" ],
          [ "Business", "Sure. Can you confirm the account details?" ],
          [ "Agent", request.subscription_details ],
          [ "Business", "Thank you, I found it. That is done." ],
          [ "Agent", "Great, thank you for your help. Goodbye." ]
        ]
      when "voicemail"
        [
          [ "Business", "You have reached #{call.callee}. Please leave a message." ],
          [ "Agent", "Hi, I'm an AI assistant calling for #{request.user.full_name}. I will call back later." ]
        ]
      else
        []
      end
    end
  end
end
