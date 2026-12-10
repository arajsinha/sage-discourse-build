# frozen_string_literal: true

require "rails_helper"

# NOTE: see spec/mechanisms_client_spec.rb header — per-task gate was
# scripts/verify_task5_controller.rb via rails runner (real in-process request)
# against the live corpus.
describe "SAGE agent knowledge search", type: :request do
  it "returns cq-shaped {data:[...]} for a valid query" do
    DiscourseSage::KnowledgeSearch
      .stubs(:call)
      .returns(data: [{ "id" => "ku_#{"a" * 32}", "insight" => { "summary" => "x" } }])
    get "/sage/knowledge/search.json", params: { query: "principal propagation", limit: 5 }
    expect(response.status).to eq(200)
    expect(response.parsed_body["data"].first["id"]).to eq("ku_#{"a" * 32}")
  end

  it "400s on a blank query" do
    get "/sage/knowledge/search.json", params: { query: "" }
    expect(response.status).to eq(400)
  end

  it "passes domains through to the service" do
    DiscourseSage::KnowledgeSearch
      .expects(:call)
      .with(has_entries(query: "x", domains: ["cap"]))
      .returns(data: [])
    get "/sage/knowledge/search.json", params: { query: "x", domains: ["cap"] }
    expect(response.status).to eq(200)
  end
end
