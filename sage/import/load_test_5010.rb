# frozen_string_literal: true
#
# Test loader: 50 answered + 10 unanswered SO questions into sage-dev Discourse.
#   question -> topic (first post = question body); answer(KU) -> reply post;
#   accepted -> discourse-solved; authors attributed to real staged users;
#   + sage_knowledge_units + sage_ku_embeddings rows; + user custom fields
#   (reputation/badges/history). Evidence defaults where absent. NO email.
# Reads /tmp/test_bundle.json. Additive; run once after wipe.

require "json"
b = JSON.parse(File.read(ENV["SAGE_TEST_BUNDLE"] || "/tmp/test_bundle.json"))
admin = User.where(admin: true).where("id > 0").first || Discourse.system_user
conn = ActiveRecord::Base.connection

def pg_array(a)
  "{" + (a || []).map { |s| "\"#{s.to_s.gsub('"', '\"')}\"" }.join(",") + "}"
end

cat = Category.find_by(name: "SAP Q&A") ||
      Category.create!(name: "SAP Q&A", user: Discourse.system_user, color: "0088CC", text_color: "FFFFFF")

# ── users: staged + reputation/badge custom fields (NO email). keyed by so user_id ──
# also loads source-facts: real SO join date, bio, top-tags (native fields where possible).
def strip_html(s)
  return "" if s.nil?
  s.gsub(/<[^>]+>/, " ").gsub(/&[a-z]+;/, " ").gsub(/\s+/, " ").strip
end

id_to_user = {}
b["users"].each do |uid, u|
  name = u["name"].to_s
  next if name.strip.empty?
  uname = UserNameSuggester.suggest(name)
  usr = User.find_by(username_lower: uname.downcase) ||
        User.create!(username: uname, name: name, staged: true,
                     email: "#{uname.downcase}-#{uid}@staged.invalid", active: false, approved: false)
  # real SO join date -> native created_at (source fact, not derivable)
  if u["creation_date"] && usr.staged?
    ts = Time.at(u["creation_date"].to_i) rescue nil
    usr.update_column(:created_at, ts) if ts && ts.year > 2000
  end
  # bio -> native user profile bio_raw (HTML stripped to text)
  bio = strip_html(u["about_me"])
  if !bio.empty? && usr.user_profile
    usr.user_profile.update_column(:bio_raw, bio[0, 3000])
  end
  usr.custom_fields["so_reputation"]     = u["reputation"]
  usr.custom_fields["so_user_type"]      = u["user_type"]
  usr.custom_fields["so_answer_count"]   = u["answer_count"]
  usr.custom_fields["so_question_count"] = u["question_count"]
  usr.custom_fields["so_up_vote_count"]  = u["up_vote_count"]
  usr.custom_fields["so_badge_count"]    = (u["badges"] || []).size
  usr.custom_fields["so_badges"]         = (u["badges"] || []).map { |x| x["name"] }.join(", ")
  # top-tags (expertise) -> custom field (names, by answer_score desc; full set as JSON)
  tt = u["top_tags"] || []
  usr.custom_fields["so_top_tags"]       = tt.map { |t| t["tag"] }.join(", ")
  usr.custom_fields["so_top_tags_json"]  = tt.to_json
  usr.save_custom_fields
  id_to_user[uid.to_s] = usr
end
poster = ->(id) { id_to_user[id.to_s] || admin }

# ── questions -> topics ──
qkey_to_topic = {}
(b["questions_answered"] + b["questions_unanswered"]).each do |q|
  tags = (JSON.parse(q["tags"] || "[]") rescue [])
  t = PostCreator.create!(
    poster.call(q["asker_id"]),
    title: (q["title"].to_s.empty? ? "(untitled)" : q["title"])[0, 250],
    raw: (q["body"].to_s.empty? ? "(imported question)" : q["body"]),
    category: cat.id, tags: tags.first(5), skip_validations: true, import_mode: true,
  ).topic
  t.custom_fields["so_key"] = q["key"]
  t.custom_fields["so_views"] = q["views"]
  t.save_custom_fields
  qkey_to_topic[q["key"]] = t
end

# ── answers (KUs) -> reply posts + sage tables ──
accepted_posts = {}
loaded_ku = 0
loaded_vec = 0
b["kus"].each do |k|
  topic = qkey_to_topic[k["so_key"]]
  next unless topic
  body = (k["body_markdown"].to_s.empty? ? (k["summary"].to_s.empty? ? "(answer)" : k["summary"]) : k["body_markdown"])
  reply = PostCreator.create!(
    poster.call(k["author_id"]),
    topic_id: topic.id, raw: body, skip_validations: true, import_mode: true,
  )
  reply.custom_fields["sage_ku_id"] = k["ku_id"]
  reply.save_custom_fields
  acc = (k["is_accepted"] == true)
  accepted_posts[topic.id] = reply if acc

  tiers = (k["evidence_list"] || []).map { |e| e.is_a?(Hash) ? e["tier"] : nil }.compact
  trust = %w[tested applied reasoned].find { |x| tiers.include?(x) } || "unverified"

  res = conn.exec_query(
    <<~SQL,
      INSERT INTO sage_knowledge_units
        (post_id, topic_id, created_by_user_id, status, scope_tier, trust_tier,
         confidence, confirmations, summary, detail, action,
         domains, evidence_list, so_id, so_score, so_accepted, updated_at)
      VALUES
        ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13::jsonb,$14,$15,$16,now())
      ON CONFLICT (post_id) DO UPDATE SET confidence=EXCLUDED.confidence, updated_at=now()
      RETURNING id
    SQL
    "sku-insert",
    [
      reply.id, topic.id, reply.user_id, "active",
      (k["tier"] || "local"), trust,
      (k["confidence"] || 0.5).to_f, (k["confirmations"] || 0).to_i,
      k["summary"].to_s[0, 500], body, "",
      pg_array(k["domains"].is_a?(Array) ? k["domains"] : []),
      (k["evidence_list"] || []).to_json,
      k["so_answer_id"].to_i,
      (k["score"].is_a?(Integer) ? k["score"] : nil), acc,
    ]
  )
  ku_row_id = res.rows.first&.first
  loaded_ku += 1

  if k["vector"].is_a?(Array) && !k["vector"].empty? && ku_row_id
    conn.exec_query(
      "INSERT INTO sage_ku_embeddings (ku_id, embedding) VALUES ($1, $2::vector) " \
      "ON CONFLICT (ku_id) DO UPDATE SET embedding = EXCLUDED.embedding",
      "sku-embed", [ku_row_id, "[" + k["vector"].map(&:to_f).join(",") + "]"]
    )
    loaded_vec += 1
  end
end

# ── mark accepted answers solved ──
solved = 0
if defined?(DiscourseSolved)
  accepted_posts.each do |_tid, post|
    begin
      DiscourseSolved.accept_answer!(post, admin); solved += 1
    rescue => e
      puts "solved skip: #{e.message}"
    end
  end
end

puts "LOADED topics=#{qkey_to_topic.size} kus=#{loaded_ku} vectors=#{loaded_vec} " \
     "users=#{id_to_user.size} solved=#{solved}"
