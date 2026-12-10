# frozen_string_literal: true

# name: discourse-sage
# about: SAGE knowledge units in Discourse — reads the sage_* tables, derives trust/
#        freshness/related via the stateless mechanisms service, and surfaces SO
#        reputation/badges on profiles. Additive; Discourse core untouched.
# version: 0.1.0
# authors: SAGE (workstream B/C)
# required_version: 3.5.0

enabled_site_setting :sage_enabled

register_asset "stylesheets/sage.scss"

# Admin nav entry for the agent-vs-human analytics page (item 4). The route + page
# are in assets/javascripts/.../admin-plugins/sage-analytics; this makes it appear in
# the admin plugin sidebar (otherwise URL-only).
add_admin_route "sage.analytics.title", "sage-analytics"

module ::DiscourseSage
  PLUGIN_NAME = "discourse-sage"
end

require_relative "lib/discourse_sage/engine"

after_initialize do
  # ── shared plumbing (skeleton) — item-2 and item-4 build on these ──
  require_relative "lib/discourse_sage/mechanisms_client"   # HTTP client -> stateless mechanisms service
  require_relative "lib/discourse_sage/ku_serializer"       # flat KU columns -> cq nested envelope (agent search)
  require_relative "app/services/discourse_sage/knowledge_search"  # agent search orchestrator
  require_relative "app/models/discourse_sage/knowledge_unit"
  require_relative "app/models/discourse_sage/ku_embedding"
  require_relative "app/models/discourse_sage/ku_event"

  # Expose the original SAGE ku_id + kind on the post serializer so the front-end
  # can look up the KU for a post. (Panel rendering itself is item 2.)
  add_to_serializer(:post, :sage_ku_id, include_condition: -> { object.custom_fields["sage_ku_id"].present? }) do
    object.custom_fields["sage_ku_id"]
  end

  # Surface SO reputation/badges/top-tags custom fields so the user profile can show
  # them (item 2 adds the actual profile section; this just whitelists the fields).
  %w[so_reputation so_user_type so_badge_count so_badges so_top_tags
     so_answer_count so_question_count so_up_vote_count].each do |f|
    allow_staff_user_custom_field(f) if respond_to?(:allow_staff_user_custom_field)
    register_editable_user_custom_field(f) if respond_to?(:register_editable_user_custom_field)
  end

  # item-2 (KU knowledge panel + profile rendering)  -> lib/discourse_sage/knowledge_panel.rb
  # item-4 (usage events + analytics)                -> lib/discourse_sage/analytics.rb
  # Each is required here by its own agent; kept as separate files to avoid collision.
  require_relative "lib/discourse_sage/knowledge_panel" if File.exist?(File.join(__dir__, "lib/discourse_sage/knowledge_panel.rb"))
  require_relative "lib/discourse_sage/analytics" if File.exist?(File.join(__dir__, "lib/discourse_sage/analytics.rb"))

  # homepage: public top-contributors leaderboard (ranked by SO reputation).
  require_relative "lib/discourse_sage/contributors"
  require_relative "app/controllers/discourse_sage/contributors_controller"
  require_relative "app/controllers/discourse_sage/knowledge_controller"  # agent search endpoint

  # Lock the SAGE community theme as the site default across deploys. The image
  # re-seeds its own baked theme as default on every boot, bumping ours out;
  # this re-asserts the configured theme if it exists and isn't already default.
  # Idempotent. Admins can disable via the sage_lock_default_theme setting.
  if SiteSetting.respond_to?(:sage_lock_default_theme) && SiteSetting.sage_lock_default_theme
    begin
      name = SiteSetting.sage_default_theme_name.presence || "SAGE Forum"
      theme = Theme.where(name: name).order(:id).last
      if theme && !theme.component && SiteSetting.default_theme_id != theme.id
        theme.set_default!
        Rails.logger.info("[discourse-sage] locked default theme -> #{name} (id=#{theme.id})")
      end
    rescue => e
      Rails.logger.warn("[discourse-sage] default-theme lock skipped: #{e.class}: #{e.message}")
    end
  end
end
