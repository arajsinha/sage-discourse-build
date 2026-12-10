# frozen_string_literal: true

module ::DiscourseSage
  # Agent-facing semantic search over the KU corpus — the Discourse-native
  # replacement for cq's GET /api/v1/sap/knowledge/search. Returns cq's envelope
  # ({ "data": [ <nested KU> ] }) so the MCP search_knowledge tool works unchanged
  # once re-pointed here (a pure CQ_BASE_URL swap).
  #
  # Auth: deliberately NOT gated this run. The agent-surface auth (how the MCP
  # caller authenticates) travels with the deferred re-point; for now the endpoint
  # is reachable like the public contributors endpoint. (A one-line requires_login
  # add gates it later if desired.)
  class KnowledgeController < ::ApplicationController
    requires_plugin ::DiscourseSage::PLUGIN_NAME

    # Allow plain .json / non-XHR agent requests and skip the logged-in preload.
    skip_before_action :check_xhr, :preload_json

    # GET /sage/knowledge/search?query=&limit=&domains[]=
    def search
      query = params[:query].to_s
      if query.strip.empty? || query.length > 256
        raise Discourse::InvalidParameters, "query must be 1–256 characters"
      end

      limit = params[:limit].presence&.to_i || DiscourseSage::KnowledgeSearch::DEFAULT_LIMIT
      domains = params[:domains].presence
      domains = Array(domains).map(&:to_s) if domains

      render json: DiscourseSage::KnowledgeSearch.call(query: query, domains: domains, limit: limit)
    end
  end
end
