# frozen_string_literal: true

require "rails_helper"

# NOTE: see spec/mechanisms_client_spec.rb header — per-task gate was
# scripts/verify_task4_serializer.rb via rails runner against the live corpus.
# Reconstructs cq's nested unit envelope so the MCP _slim_unit parser is unchanged.
describe DiscourseSage::KuSerializer do
  describe ".to_cq_hash" do
    let(:ku) do
      DiscourseSage::KnowledgeUnit.new(
        ku_id: "ku_#{"a" * 32}", summary: "S", detail: "D", action: "A",
        domains: ["cap"], confidence: 0.7, so_accepted: true, so_score: 12,
        so_views: 300, topic_id: 42, status: "active",
      )
    end

    it "nests insight/evidence/extensions as cq does and excludes created_by" do
      h = described_class.to_cq_hash(ku)
      expect(h["id"]).to eq(ku.ku_id)
      expect(h["domains"]).to eq(["cap"])
      expect(h).not_to have_key("created_by")
      expect(h["insight"]).to eq("summary" => "S", "detail" => "D", "action" => "A")
      expect(h["evidence"]["confidence"]).to eq(0.7)
      expect(h["extensions"]["okf:accepted"]).to be(true)
      expect(h["extensions"]["okf:score"]).to eq(12)
      expect(h["extensions"]["okf:url"]).to include("/t/")
    end

    it "always carries the sibling two-axis keys and governance keys" do
      h = described_class.to_cq_hash(ku)
      expect(h).to include("question_id", "question_title", "is_primary",
                           "effective_confidence", "freshness", "contested")
    end
  end
end
