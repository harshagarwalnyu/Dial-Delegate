# A subscription tier and its limits, read from config/plans.yml.
class Plan
  class UnknownPlanError < StandardError; end

  DEFAULT_TIER = "free".freeze

  attr_reader :tier, :price, :monthly_call_requests, :monthly_call_minutes, :features

  class << self
    def find(tier)
      tier = (tier.presence || DEFAULT_TIER).to_s
      config = configs[tier.to_sym]
      raise UnknownPlanError, "No plan named #{tier}" unless config

      new(tier: tier, **config)
    end

    def tiers
      configs.keys.map(&:to_s)
    end

    def all
      tiers.map { |tier| find(tier) }
    end

    private

    def configs
      @configs ||= Rails.application.config_for(:plans)
    end
  end

  def initialize(tier:, price:, monthly_call_requests:, monthly_call_minutes:, features:)
    @tier = tier
    @price = BigDecimal(price)
    @monthly_call_requests = monthly_call_requests
    @monthly_call_minutes = monthly_call_minutes
    @features = features
  end

  def name
    tier.capitalize
  end

  def free?
    tier == DEFAULT_TIER
  end

  def feature_enabled?(feature)
    features.include?(feature.to_s)
  end
end
