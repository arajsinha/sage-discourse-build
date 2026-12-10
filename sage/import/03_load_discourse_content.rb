# frozen_string_literal: true
#
# SAGE 50-record sample loader into Discourse (sage-dev).
# Reads a JSON bundle (path in SAGE_SAMPLE_JSON, default /tmp/sage50_discourse.json)
# and creates Discourse content via Discourse APIs only (no raw INSERTs).
# Idempotent: skips users/topics/KUs already present (by so_user_id / so_key / sage_ku_id).
#
# Run:  kubectl -n sage-dev exec -i deploy/sage-discourse-web -c discourse -- \
#         env RAILS_ENV=production SAGE_SAMPLE_JSON=/tmp/sage50_discourse.json \
#         bin/rails runner /var/www/discourse/sage_sample_load.rb
# (copy this file into the pod first, or pipe via `bin/rails runner -` )
#
# Writes ONLY to the sage-dev Discourse DB. No emails stored (staged users, no email).

require "json"

data = JSON.parse(File.read(ENV["SAGE_SAMPLE_JSON"] || "/tmp/sage50_discourse.json"))
admin = User.where(admin: true).where("id > 0").first || Discourse.system_user

def category(name)
  Category.find_by(name: name) ||
    Category.create!(name: name, user: Discourse.system_user, color: "0088CC", text_color: "FFFFFF")
end

so_cat = category("Stack Overflow")
ku_cat = category("Knowledge Units")

# --- tags ---
data["tags"].each { |t| Tag.find_or_create_by!(name: t[0, 60]) } if SiteSetting.tagging_enabled

# --- staged users (username + name only, NO email) ---
name_to_user = {}
data["users"].each do |u|
  name = (u["name"] || "").strip
  next if name.empty?
  uname = UserNameSuggester.suggest(name)
  existing = User.find_by(username_lower: uname.downcase)
  user =
    existing ||
    User.create!(
      username: uname,
      name: name,
      staged: true,
      email: "#{uname.downcase}@staged.invalid", # placeholder; staged users need a value
      active: false,
      approved: false,
    )
  name_to_user[u["name"]] = user
end

# --- SO questions -> topics (skip if already imported by so_key custom field) ---
so_key_to_topic = {}
data["topics"].each do |t|
  existing = TopicCustomField.where(name: "so_key", value: t["so_key"]).first
  if existing
    so_key_to_topic[t["so_key"]] = existing.topic_id
    next
  end
  poster = name_to_user[t["asker"]] || Discourse.system_user
  tags = SiteSetting.tagging_enabled ? (t["tags"] || []).first(5) : []
  result =
    PostCreator.create!(
      poster,
      title: t["title"],
      raw: t["raw"].presence || "(imported from Stack Overflow)",
      category: so_cat.id,
      tags: tags,
      skip_validations: true,
      import_mode: true,
    )
  topic = result.topic
  topic.custom_fields["so_key"] = t["so_key"]
  topic.save_custom_fields
  so_key_to_topic[t["so_key"]] = topic.id
end

# --- KUs -> topics in Knowledge Units (skip by sage_ku_id) ---
data["kus"].each do |k|
  next if TopicCustomField.where(name: "sage_ku_id", value: k["ku_id"]).exists?
  src = so_key_to_topic[k["so_key"]]
  link = src ? "\n\nSource: #{Discourse.base_url}/t/#{src}" : ""
  body = +"#{k["detail"]}\n\n**Action:** #{k["action"]}#{link}"
  tags = SiteSetting.tagging_enabled ? (k["domains"] || []).first(5).map { |d| d.to_s[0, 60] } : []
  result =
    PostCreator.create!(
      admin,
      title: k["summary"],
      raw: body.presence || "(knowledge unit)",
      category: ku_cat.id,
      tags: tags,
      skip_validations: true,
      import_mode: true,
    )
  t = result.topic
  t.custom_fields["sage_ku_id"] = k["ku_id"]
  t.save_custom_fields
end

puts "done: SO topics=#{Topic.where(category_id: so_cat.id).count} KU topics=#{Topic.where(category_id: ku_cat.id).count} staged_users=#{User.where(staged: true).count}"
