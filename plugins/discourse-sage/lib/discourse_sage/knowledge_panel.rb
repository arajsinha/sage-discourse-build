# frozen_string_literal: true
module ::DiscourseSage
  # Item 2 — the "Knowledge at a glance" + "Trust & Verification" panel.
  #
  # Assembles, for one KU (DiscourseSage::KnowledgeUnit over `sage_knowledge_units`),
  # the data the topic view renders. Everything trust-related is DERIVED at read time
  # by the stateless mechanisms service (DiscourseSage::MechanismsClient.confidence) —
  # effective_confidence, freshness, contested, independent verifiers are NEVER stored.
  #
  # Fail-soft contract: if the mechanisms service is unreachable / returns nil (e.g. no
  # IAS token at runtime), we fall back to the stored `ku.confidence` and leave the
  # derived-only fields nil, so the panel still renders.
  module KnowledgePanel
    module_function

    # Build the panel hash for a KU. Returns nil when `ku` is nil so callers can
    # skip rendering for non-KU posts.
    #
    #   {
    #     type:, confidence:, effective_confidence:, freshness:, tier:,
    #     verifiers:, contested:, so_score:, so_accepted:, related:[{topic_id,title}]
    #   }
    def for_ku(ku)
      return nil if ku.nil?

      gov = begin
        DiscourseSage::MechanismsClient.confidence(ku)
      rescue => e
        Rails.logger.warn("[discourse-sage] knowledge_panel confidence failed: #{e.class}: #{e.message}")
        nil
      end

      stored = ku.confidence.to_f
      # Fail soft: use the mechanism's derived value when present, else the stored scalar.
      effective = gov && gov["effective"] ? gov["effective"].to_f : stored
      freshness = gov && gov["freshness"]
      contested = gov ? !!gov["contested"] : false
      verification = gov && gov["verification"]
      verifiers = independent_verifiers(verification)

      {
        type: ku.try(:kind),
        confidence: stored,
        effective_confidence: effective,
        freshness: freshness,                      # fresh | aging | stale | nil
        tier: ku.try(:trust_tier),
        verifiers: verifiers,                      # count of independent confirmers, or nil
        contested: contested,
        so_score: ku.try(:so_score),
        so_accepted: ku.try(:so_accepted),
        related: related_topics(ku),
      }
    end

    # Pull a count of independent verifiers out of the mechanism's `verification`
    # sub-hash. The service may express it as distinct_submitters / verifiers / count;
    # accept whichever is present. nil when we have nothing to show.
    def independent_verifiers(verification)
      return nil if verification.nil?
      if verification.is_a?(Hash)
        v = verification["distinct_submitters"] ||
            verification["independent_verifiers"] ||
            verification["verifiers"] ||
            verification["total"] ||
            verification["count"]
        v.nil? ? nil : v.to_i
      else
        verification.to_i
      end
    end

    # Map the pgvector nearest-neighbour ku_ids back to their topics for display.
    # Fail-soft: any DB error -> [] (panel still renders without a Related list).
    def related_topics(ku, limit: 5)
      return [] if ku.nil? || ku.ku_id.nil?
      pairs = DiscourseSage::KuEmbedding.related(ku.ku_id, limit: limit) # [[ku_id, dist], ...]
      ku_ids = pairs.map { |ku_id, _dist| ku_id }
      return [] if ku_ids.empty?

      # Resolve neighbour KUs -> topics, preserving nearest-first order.
      units = DiscourseSage::KnowledgeUnit.where(ku_id: ku_ids).includes(:topic).index_by(&:ku_id)
      ku_ids.filter_map do |kid|
        neighbour = units[kid]
        next if neighbour.nil?
        topic = neighbour.topic
        next if topic.nil?
        { topic_id: topic.id, title: topic.title }
      end
    rescue => e
      Rails.logger.warn("[discourse-sage] knowledge_panel related failed: #{e.class}: #{e.message}")
      []
    end
  end

  # ── Controller: GET /sage/ku/:post_id -> panel JSON ──
  # Thin Discourse glue around KnowledgePanel.for_ku. Read-only; reachable without
  # login so the topic view can fetch it. Panel-assembly logic is unit-tested
  # (knowledge_panel_spec.rb) against KnowledgePanel directly.
  class KnowledgePanelController < ::ApplicationController
    requires_plugin DiscourseSage::PLUGIN_NAME
    skip_before_action :check_xhr, :redirect_to_login_if_required

    def show
      ku = DiscourseSage::KnowledgeUnit.for_post(params[:post_id].to_i)
      return render(json: { error: "no knowledge unit for post" }, status: 404) if ku.nil?

      render json: DiscourseSage::KnowledgePanel.for_ku(ku)
    end
  end

  # ── Serializer wiring ──
  # Registered at require time (this file is required from plugin.rb's after_initialize
  # block). We resolve the live plugin instance and use its add_to_serializer so the
  # attrs honour `sage_enabled`. Kept here (not in plugin.rb) so item-2 owns its own
  # registration and never collides with item-4.
  #
  #   post.sage_panel  -> the full panel hash (nil for non-KU posts)
  #   user.sage_profile -> SO reputation/badges/top-tags from user custom fields
  module Registrar
    module_function

    def register!
      plugin = ::Discourse.plugins_by_name["discourse-sage"]
      return if plugin.nil?

      # Panel data onto the post serializer so the topic view can render it inline.
      plugin.add_to_serializer(
        :post,
        :sage_panel,
        include_condition: -> { object.custom_fields["sage_ku_id"].present? },
      ) do
        ku = DiscourseSage::KnowledgeUnit.for_post(object.id)
        DiscourseSage::KnowledgePanel.for_ku(ku)
      end

      # SO reputation/badges/top-tags onto the user serializer (profile + user-card).
      so_profile = lambda do
        cf = object.custom_fields
        {
          reputation: cf["so_reputation"],
          user_type: cf["so_user_type"],
          badge_count: cf["so_badge_count"],
          badges: cf["so_badges"],
          top_tags: cf["so_top_tags"],
          answer_count: cf["so_answer_count"],
          question_count: cf["so_question_count"],
          up_vote_count: cf["so_up_vote_count"],
        }
      end
      has_so = -> { object.custom_fields["so_reputation"].present? }

      plugin.add_to_serializer(:user, :sage_profile, include_condition: has_so, &so_profile)
      # User-card serializer powers the hover card; expose there too when available.
      if %w[UserCardSerializer].any? { |n| Object.const_defined?(n) }
        plugin.add_to_serializer(:user_card, :sage_profile, include_condition: has_so, &so_profile)
      end
    end
  end
end

DiscourseSage::Registrar.register!
