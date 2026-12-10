# frozen_string_literal: true

require "rails_helper"

# NOTE: see spec/mechanisms_client_spec.rb header — RSpec cannot run in the available
# envs; the per-task gate was scripts/verify_task2_search.rb via rails runner against
# the live 81-KU corpus. This spec needs the sage_* tables, which are NOT created by a
# plugin migration (B's live-cluster artifact) — a future CI must create them from
# sage-discourse-prep/contracts/schema.sql before this runs.
describe DiscourseSage::KnowledgeUnit do
  describe ".search" do
    it "returns active, non-superseded KUs as [ku_id, distance] ascending by cosine" do
      vec = Array.new(384) { 0.1 }
      rows = described_class.search(vec, limit: 5)
      expect(rows).to be_an(Array)
      rows.each do |ku_id, dist|
        expect(ku_id).to start_with("ku_")
        expect(dist).to be_a(Numeric)
      end
      expect(rows.map { |_, d| d }).to eq(rows.map { |_, d| d }.sort)
      returned = described_class.where(ku_id: rows.map(&:first))
      expect(returned.all? { |u| u.status == "active" && u.superseded_by_id.nil? }).to be(true)
    end

    it "restricts results to the requested domains" do
      vec = Array.new(384) { 0.1 }
      rows = described_class.search(vec, domains: ["cap"], limit: 10)
      returned = described_class.where(ku_id: rows.map(&:first))
      expect(returned.all? { |u| (u.domains || []).include?("cap") }).to be(true)
    end
  end
end
