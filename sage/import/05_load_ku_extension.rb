# frozen_string_literal: true
#
# 05 — backfill sage_knowledge_units (+ sage_ku_embeddings) from the bundle.
# Run AFTER 04 (which created the reply posts and stamped PostCustomField sage_ku_id)
# and AFTER contracts/schema.sql has been applied to the DB.
#
# Layer 2: the fields native Discourse can't hold (tier, confidence, evidence, context,
# extensions, full-precision vector). Keyed to the answer POST via sage_ku_id -> post_id,
# and to the question TOPIC via that post's topic_id. Vectors copied, not recomputed.
#
# Additive: writes ONLY to sage_* tables. Touches no core table. Idempotent (upsert by ku_id).
#
# Run: bin/rails runner 05_load_ku_extension.rb   (SAGE_SAMPLE_JSON set)

require "json"

data = JSON.parse(File.read(ENV["SAGE_SAMPLE_JSON"] || "/tmp/sage_extract/discourse.json"))
conn = ActiveRecord::Base.connection

def pg_array(arr)
  "{" + (arr || []).map { |s| "\"#{s.to_s.gsub('"', '\"')}\"" }.join(",") + "}"
end

def pg_vector(arr)
  return nil unless arr.is_a?(Array) && !arr.empty?
  "[" + arr.map { |x| x.to_f }.join(",") + "]"
end

loaded = 0
skipped_no_post = 0
loaded_vectors = 0

data["kus"].each do |k|
  pcf = PostCustomField.find_by(name: "sage_ku_id", value: k["ku_id"])
  unless pcf
    skipped_no_post += 1   # KU not loaded as a post (orphan question skipped in 04)
    next
  end
  post = Post.find_by(id: pcf.post_id)
  next unless post

  # trust_tier = maturity rollup from the strongest evidence tier present (else unverified)
  ev = k["evidence_list"] || k["evidence"] || []
  ev = [] unless ev.is_a?(Array)
  tiers = ev.map { |e| e.is_a?(Hash) ? e["tier"] : nil }.compact
  trust = %w[tested applied reasoned].find { |t| tiers.include?(t) } || "unverified"

  # upsert by post_id (stable link); returns the sage_knowledge_units.id for the embedding
  row = conn.exec_query(
    <<~SQL,
      INSERT INTO sage_knowledge_units
        (post_id, topic_id, created_by_user_id, status, scope_tier, trust_tier,
         confidence, confirmations, summary, detail, action,
         domains, languages, frameworks, pattern,
         evidence_list, last_evidence_at, so_id, so_score, so_accepted, so_views, updated_at)
      VALUES
        ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16::jsonb,$17,$18,$19,$20,$21,now())
      ON CONFLICT (post_id) DO UPDATE SET
        topic_id=EXCLUDED.topic_id, status=EXCLUDED.status,
        scope_tier=EXCLUDED.scope_tier, trust_tier=EXCLUDED.trust_tier,
        confidence=EXCLUDED.confidence, confirmations=EXCLUDED.confirmations,
        summary=EXCLUDED.summary, detail=EXCLUDED.detail, action=EXCLUDED.action,
        domains=EXCLUDED.domains, languages=EXCLUDED.languages, frameworks=EXCLUDED.frameworks,
        pattern=EXCLUDED.pattern, evidence_list=EXCLUDED.evidence_list,
        last_evidence_at=EXCLUDED.last_evidence_at, so_id=EXCLUDED.so_id,
        so_score=EXCLUDED.so_score, so_accepted=EXCLUDED.so_accepted, so_views=EXCLUDED.so_views,
        updated_at=now()
      RETURNING id
    SQL
    "sku-upsert",
    [
      post.id, post.topic_id, post.user_id,
      k["status"] || "active", k["tier"] || "local", trust,
      (k["confidence"] || 0.5).to_f, (k["confirmations"] || 0).to_i,
      k["summary"].to_s, k["detail"].to_s, k["action"].to_s,
      pg_array(k["domains"]), pg_array(k["languages"]), pg_array(k["frameworks"]), k["pattern"].to_s,
      (k["evidence_list"] || k["extensions"]&.dig("cq:evidence") || []).to_json,
      k["last_confirmed"] || k["last_evidence_at"],
      k["so_id"] || k["so_answer_id"], k["so_score"], (k["so_accepted"] ? true : false), k["so_views"],
    ],
  )
  ku_row_id = row.first["id"]
  loaded += 1

  vec = pg_vector(k["vector"])
  if vec
    conn.exec_update(
      "INSERT INTO sage_ku_embeddings (ku_id, embedding) VALUES ($1, $2::vector) " \
      "ON CONFLICT (ku_id) DO UPDATE SET embedding=EXCLUDED.embedding",
      "sku-embed", [ku_row_id, vec],
    )
    loaded_vectors += 1
  end
end

puts "done: sage_knowledge_units=#{loaded} embeddings=#{loaded_vectors} " \
     "skipped (no post / orphan)=#{skipped_no_post}"
