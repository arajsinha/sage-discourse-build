# frozen_string_literal: true
#
# SAGE 50-record loader into Discourse (sage-dev) — CORRECTED STRUCTURE.
#
# Q&A shape (SO-style, Discourse-idiomatic):
#   question  -> a TOPIC (its first post = the question body)
#   each KU    -> a REPLY POST in that topic (NOT a separate topic)
#   accepted KU -> marked as the solution (discourse-solved)
# So search/browse shows QUESTIONS (topics); opening one shows the answers (KU posts)
# below, like Stack Overflow. KUs no longer pollute the topic list.
#
# Supersedes the earlier loader which made each KU its own topic in a separate
# "Knowledge Units" category (wrong: duplicated answers as top-level questions,
# linked only by a Source URL). There is NO "Knowledge Units" category here.
#
# Additive: Discourse APIs only (PostCreator), no raw INSERTs into core tables.
# The KU-specific fields (confidence/evidence/tier/vector/extensions) are loaded
# SEPARATELY into sage_knowledge_units by 04_load_ku_extension.rb, keyed by the
# post id this loader stamps as PostCustomField "sage_ku_id".
#
# Idempotent: skips questions by so_key, KUs by sage_ku_id (on the post).
#
# Run: bin/rails runner 04_load_discourse_content.rb   (SAGE_SAMPLE_JSON set)

require "json"

data = JSON.parse(File.read(ENV["SAGE_SAMPLE_JSON"] || "/tmp/sage50_discourse.json"))
admin = User.where(admin: true).where("id > 0").first || Discourse.system_user

def category(name)
  Category.find_by(name: name) ||
    Category.create!(name: name, user: Discourse.system_user, color: "0088CC", text_color: "FFFFFF")
end

qa_cat = category("SAP Q&A")   # one category; questions are topics, KUs are replies

# --- tags ---
data["tags"].each { |t| Tag.find_or_create_by!(name: t[0, 60]) } if SiteSetting.tagging_enabled

# --- staged users (username + name only, placeholder email) ---
name_to_user = {}
data["users"].each do |u|
  name = (u["name"] || "").strip
  next if name.empty?
  uname = UserNameSuggester.suggest(name)
  name_to_user[u["name"]] =
    User.find_by(username_lower: uname.downcase) ||
    User.create!(username: uname, name: name, staged: true,
                 email: "#{uname.downcase}@staged.invalid", active: false, approved: false)
end

# --- questions -> topics (first post = question body) ---
so_key_to_topic = {}
data["topics"].each do |t|
  existing = TopicCustomField.where(name: "so_key", value: t["so_key"]).first
  if existing
    so_key_to_topic[t["so_key"]] = existing.topic_id
    next
  end
  poster = name_to_user[t["asker"]] || Discourse.system_user
  tags = SiteSetting.tagging_enabled ? (t["tags"] || []).first(5) : []
  result = PostCreator.create!(
    poster,
    title: t["title"],
    raw: t["raw"].presence || "(imported from Stack Overflow)",
    category: qa_cat.id,
    tags: tags,
    skip_validations: true,
    import_mode: true,
  )
  topic = result.topic
  topic.custom_fields["so_key"] = t["so_key"]
  topic.save_custom_fields
  so_key_to_topic[t["so_key"]] = topic.id
end

# --- KUs -> REPLY POSTS in their question's topic ---
accepted_post_for_topic = {}
data["kus"].each do |k|
  next if PostCustomField.where(name: "sage_ku_id", value: k["ku_id"]).exists?
  topic_id = so_key_to_topic[k["so_key"]]
  next unless topic_id   # orphan KU (no imported question) -> skipped; see note below

  # body: detail then action, as a readable answer (htmlmd already applied in transform)
  body = +k["detail"].to_s
  body << "\n\n**Action:** #{k["action"]}" if k["action"].to_s.strip.length > 0

  reply = PostCreator.create!(
    admin,
    topic_id: topic_id,                 # <-- makes it a REPLY in the question topic
    raw: body.presence || "(knowledge unit)",
    skip_validations: true,
    import_mode: true,
  )
  reply.custom_fields["sage_ku_id"] = k["ku_id"]
  reply.save_custom_fields
  accepted_post_for_topic[topic_id] = reply if k["is_accepted"]
end

# --- mark accepted answers as the solution (discourse-solved), if present ---
if defined?(DiscourseSolved)
  accepted_post_for_topic.each do |topic_id, post|
    begin
      DiscourseSolved.accept_answer!(post, admin) if post
    rescue => e
      puts "solved-mark skipped for topic #{topic_id}: #{e.message}"
    end
  end
end

q = Topic.where(category_id: qa_cat.id).count
ku_posts = PostCustomField.where(name: "sage_ku_id").count
orphans = data["kus"].count { |k| so_key_to_topic[k["so_key"]].nil? }
puts "done: question topics=#{q} KU reply-posts=#{ku_posts} orphan KUs (no question, skipped)=#{orphans} staged_users=#{User.where(staged: true).count}"
