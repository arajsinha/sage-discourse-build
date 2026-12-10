# frozen_string_literal: true

require "rails_helper"

# NOTE (execution env): RSpec cannot run locally (Ruby 2.6, no deps) nor in the
# sage-dev pod (production image, no test gem group). This spec is the durable
# artifact for a future CI/dev env. The per-task RED->GREEN gate for this change
# was satisfied by scripts/verify_task1_mechanisms.rb run via `bin/rails runner`
# in the sage-dev pod against the live service. See plan ledger "PLAN-WIDE Ruling".
describe DiscourseSage::MechanismsClient do
  describe ".embed" do
    it "posts {kind:query,text:} to /v1/embed and returns the bare 384-float array" do
      vec = Array.new(384) { 0.1 }
      described_class
        .stubs(:post_json)
        .with("/v1/embed", { kind: "query", text: "hello" })
        .returns(vec)
      expect(described_class.embed("hello")).to eq(vec)
    end

    it "returns nil (fail-soft) when the service fails" do
      described_class.stubs(:post_json).returns(nil)
      expect(described_class.embed("hello")).to be_nil
    end
  end

  describe ".judge" do
    it "posts query/candidates/top_n to /v1/judge and returns the kept envelope" do
      cand = { id: "ku_#{"a" * 32}", summary: "s", detail: "d", action: "x", domains: ["cap"], distance: 0.3 }
      resp = { "abstained" => false, "fail_safe" => false, "kept" => [{ "id" => "ku_#{"a" * 32}", "rank" => 0 }] }
      described_class
        .stubs(:post_json)
        .with("/v1/judge", { query: "q", candidates: [cand], top_n: 5 })
        .returns(resp)
      expect(described_class.judge(query: "q", candidates: [cand], top_n: 5)).to eq(resp)
    end

    it "returns nil (fail-soft) when the service fails" do
      described_class.stubs(:post_json).returns(nil)
      expect(described_class.judge(query: "q", candidates: [], top_n: 5)).to be_nil
    end
  end
end
