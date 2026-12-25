require "rails_helper"

RSpec.describe Plan do
  describe ".find" do
    context "with the free tier" do
      subject(:plan) { described_class.find("free") }

      it "limits the user to 5 call requests and 30 call minutes a month" do
        expect(plan.monthly_call_requests).to eq(5)
        expect(plan.monthly_call_minutes).to eq(30)
      end

      it "costs nothing and enables no premium features" do
        expect(plan.price).to eq(0)
        expect(plan.features).to be_empty
      end
    end

    context "with the pro tier" do
      subject(:plan) { described_class.find("pro") }

      it "allows 100 call requests and 600 call minutes a month" do
        expect(plan.monthly_call_requests).to eq(100)
        expect(plan.monthly_call_minutes).to eq(600)
      end

      it "costs $15.00 a month" do
        expect(plan.price).to eq(BigDecimal("15.00"))
      end

      it "enables the Pro-only features" do
        expect(plan.features).to contain_exactly("live_transcription", "follow_ups", "calendar_sync")
      end
    end

    it "accepts a symbol" do
      expect(described_class.find(:pro).tier).to eq("pro")
    end

    it "treats a missing tier as the free plan" do
      expect(described_class.find(nil).tier).to eq("free")
    end

    it "raises for a tier that does not exist" do
      expect { described_class.find("enterprise") }.to raise_error(Plan::UnknownPlanError, /enterprise/)
    end
  end

  describe "#name" do
    it "is the capitalized tier" do
      expect(described_class.find("pro").name).to eq("Pro")
    end
  end

  describe "#free?" do
    it "is true only for the free plan" do
      expect(described_class.find("free")).to be_free
      expect(described_class.find("pro")).not_to be_free
    end
  end

  describe "#feature_enabled?" do
    it "is true for a feature the plan includes" do
      expect(described_class.find("pro").feature_enabled?(:follow_ups)).to be(true)
    end

    it "is false for a feature the plan does not include" do
      expect(described_class.find("free").feature_enabled?(:follow_ups)).to be(false)
    end
  end

  describe ".all" do
    it "returns a Plan for every tier, cheapest first" do
      expect(described_class.all.map(&:tier)).to eq(%w[free pro])
    end
  end

  describe ".tiers" do
    it "lists every tier in config/plans.yml" do
      expect(described_class.tiers).to eq(%w[free pro])
    end
  end
end
