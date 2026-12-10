# frozen_string_literal: true
module ::DiscourseSage
  # HTTP client for the stateless mechanisms service (contract C1). The service
  # computes; the plugin passes in the stored unit state and gets numbers back.
  # Used by item 2 to DERIVE effective_confidence / freshness / contested / verifiers
  # (so none of those are stored). Fails soft: on any error returns nil and the caller
  # falls back to the stored confidence.
  #
  # Endpoints used:
  #   POST /v1/confidence  {stored, confirmations, first_observed, last_confirmed,
  #                         evidence[], flags[], usage?, now} -> {effective, freshness,
  #                         contested, verification{...}, ...}
  #   POST /v1/judge, /v1/intake/* also live here for the write/search paths (later).
  module MechanismsClient
    module_function

    def base_url
      SiteSetting.sage_mechanisms_url.to_s.sub(%r{/\z}, "")
    end

    def timeout_s
      (SiteSetting.sage_mechanisms_timeout_ms.to_i / 1000.0).clamp(1, 120)
    end

    # Derive the governance signals for one KU. `ku` is a DiscourseSage::KnowledgeUnit.
    # Returns a hash {effective, freshness, contested, verification, ...} or nil on failure.
    def confidence(ku, flags: [], usage: nil, now: Time.now.utc)
      body = {
        stored: ku.confidence.to_f,
        confirmations: ku.confirmations.to_i,
        first_observed: ku.try(:first_observed)&.iso8601,
        last_confirmed: ku.last_confirmed_at&.iso8601,
        evidence: Array(ku.evidence_list),
        flags: flags,
        usage: usage,
        now: now.iso8601,
      }.compact
      post_json("/v1/confidence", body)
    end

    # Embed a free-text query for the agent search path. Returns the bare 384-float
    # array from /v1/embed (the parsed JSON body IS the array), or nil on failure.
    # The bge query-instruction prefix is applied by mechanisms, NOT here.
    def embed(text)
      post_json("/v1/embed", { kind: "query", text: text })
    end

    # Retrieval re-ranker. Given the query + candidate {id,text} list, returns the
    # judge envelope {abstained, fail_safe, kept:[{id,rank}]} or nil on failure.
    def judge(query:, candidates:, top_n:)
      post_json("/v1/judge", { query: query, candidates: candidates, top_n: top_n })
    end

    def post_json(path, body)
      require "net/http"
      require "json"
      uri = URI(base_url + path)
      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = (uri.scheme == "https")
      http.open_timeout = timeout_s
      http.read_timeout = timeout_s
      req = Net::HTTP::Post.new(uri.path, "content-type" => "application/json")
      req.body = body.to_json
      res = http.request(req)
      return nil unless res.is_a?(Net::HTTPSuccess)
      JSON.parse(res.body)
    rescue => e
      Rails.logger.warn("[discourse-sage] mechanisms #{path} failed: #{e.class}: #{e.message}")
      nil
    end
  end
end
