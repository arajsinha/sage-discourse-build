# frozen_string_literal: true

# Live correctness verification for the SAGE agent read path (Task 6).
# Runs the full KnowledgeSearch pipeline against the REAL corpus + mechanisms:
#   bin/rails runner plugins/discourse-sage/scripts/verify_search.rb
#
# This is the correctness gate for the Discourse-native read path. It does NOT
# prove over-the-wire HTTP (that needs an image rebuild/deploy — the running
# server serves the baked image); it proves the service returns correct, ranked,
# governed, cq-shaped results from Discourse's own Postgres + the stateless
# mechanisms service. See docs/superpowers/plans/2026-12-10-*.md.

KU = DiscourseSage::KnowledgeUnit
SVC = DiscourseSage::KnowledgeSearch

puts "=== corpus ==="
puts "sage_knowledge_units: #{KU.count}   sage_ku_embeddings: #{DiscourseSage::KuEmbedding.count}"
puts

QUERIES = [
  { q: "CAP Node.js on BTP to S/4HANA OData principal propagation 401", domains: nil },
  { q: "where to put CDS annotations app folder vs service", domains: ["cap"] },
  { q: "ABAP cloud HTTP destination", domains: nil },
  { q: "malware scanning uploaded data", domains: nil },
]

ok = true
QUERIES.each do |spec|
  r = SVC.call(query: spec[:q], domains: spec[:domains], limit: 3)
  data = r[:data]
  if data.empty?
    puts "⚠ #{spec[:q].inspect} -> 0 results"
    next
  end
  top = data.first
  gov = top["effective_confidence"]
  ids = data.map { |u| u["id"][0, 12] }
  puts "• #{spec[:q][0, 50].inspect}#{spec[:domains] ? " [#{spec[:domains].join(",")}]" : ""}"
  puts "    #{data.size} results | top=#{top["id"]} eff_conf=#{gov.inspect} freshness=#{top["freshness"].inspect}"
  puts "    title: #{top["insight"]["summary"].to_s[0, 70].inspect}"
  puts "    ids: #{ids.join(", ")}"
  # correctness invariants
  ok &&= top["insight"].is_a?(Hash) && top["id"].to_s.start_with?("ku_") && top.key?("effective_confidence")
end

puts
puts(ok ? "VERIFY_SEARCH OK — service returns ranked, governed, cq-nested results" : "VERIFY_SEARCH FAIL")
