# frozen_string_literal: true

require "rails_helper"

# NOTE: see spec/mechanisms_client_spec.rb header — per-task gate was
# scripts/verify_task3_service.rb via rails runner against the live corpus + mechanisms.
describe DiscourseSage::KnowledgeSearch do
  it "returns empty data for a blank query without embedding" do
    DiscourseSage::MechanismsClient.expects(:embed).never
    expect(described_class.call(query: "   ")).to eq(data: [])
  end

  it "clamps the judge candidate pool to 20 so limit > 5 does not 422 the judge" do
    DiscourseSage::MechanismsClient.stubs(:embed).returns(Array.new(384) { 0.1 })
    DiscourseSage::KnowledgeUnit.expects(:search).with(anything, has_entries(limit: 20)).returns([])
    described_class.call(query: "x", limit: 10)
  end

  it "fail-softs to empty data when the embedding has a non-finite element" do
    DiscourseSage::MechanismsClient.stubs(:embed).returns(Array.new(384) { 0.1 }.tap { |a| a[0] = Float::NAN })
    expect(described_class.call(query: "x")).to eq(data: [])
  end

  it "returns empty data (fail-soft) when embed fails" do
    DiscourseSage::MechanismsClient.stubs(:embed).returns(nil)
    expect(described_class.call(query: "x")).to eq(data: [])
  end

  it "clamps limit to at most 50" do
    DiscourseSage::MechanismsClient.stubs(:embed).returns(Array.new(384) { 0.1 })
    DiscourseSage::KnowledgeUnit.expects(:search).with(anything, has_entries(limit: 50)).returns([])
    described_class.call(query: "x", limit: 9999)
  end

  it "falls back to cosine order when judge returns nil" do
    DiscourseSage::MechanismsClient.stubs(:embed).returns(Array.new(384) { 0.1 })
    DiscourseSage::KnowledgeUnit.stubs(:search).returns([["ku_#{"a" * 32}", 0.1], ["ku_#{"b" * 32}", 0.2]])
    DiscourseSage::MechanismsClient.stubs(:judge).returns(nil)
    DiscourseSage::KuSerializer.stubs(:to_cq_hash) { |ku| { "id" => ku.ku_id } }
    DiscourseSage::KnowledgeUnit.stubs(:where).returns(
      [
        DiscourseSage::KnowledgeUnit.new(ku_id: "ku_#{"a" * 32}", summary: "a", detail: "d", action: "x", domains: []),
        DiscourseSage::KnowledgeUnit.new(ku_id: "ku_#{"b" * 32}", summary: "b", detail: "d", action: "x", domains: []),
      ],
    )
    ids = described_class.call(query: "x", limit: 2)[:data].map { |u| u["id"] }
    expect(ids).to eq(["ku_#{"a" * 32}", "ku_#{"b" * 32}"])
  end
end
