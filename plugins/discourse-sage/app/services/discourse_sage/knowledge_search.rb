# frozen_string_literal: true

module ::DiscourseSage
  # Agent search orchestrator — the Discourse-native read path that replaces cq's
  # /v1/sap/knowledge/search. Stateless: the vector query runs in-process against
  # Discourse's own Postgres (KnowledgeUnit.search); mechanisms is called over HTTP
  # only for embed + judge (never touches the DB).
  #
  #   embed(query) -> KnowledgeUnit.search (HNSW pool) -> build Candidates
  #     -> judge rerank (fail-soft to cosine order) -> load + serialize (cq envelope)
  #
  # Returns { data: [ <cq-nested KU hash>, ... ] }. Fail-soft everywhere: a blank
  # query or a mechanisms outage yields { data: [] } or the unjudged cosine order,
  # never a raised error.
  module KnowledgeSearch
    module_function

    MAX_LIMIT = 50
    DEFAULT_LIMIT = 5
    # Mechanisms /v1/judge caps its candidate list (JudgeRequest.candidates
    # max_length=20). The pool MUST NOT exceed this or the call 422s and the judge
    # is silently skipped — so the rerank never runs for limit > 5.
    JUDGE_MAX_CANDIDATES = 20

    def call(query:, domains: nil, limit: DEFAULT_LIMIT)
      q = query.to_s.strip
      return { data: [] } if q.empty? || q.length > 256

      lim = limit.to_i.clamp(1, MAX_LIMIT)
      vec = MechanismsClient.embed(q)
      return { data: [] } unless valid_vector?(vec)

      # Pool > final so the judge has candidates to rerank/drop, but never above the
      # judge's candidate cap (else /v1/judge 422s and the rerank is silently skipped).
      pool_n = [lim * 4, 20].max.clamp(1, JUDGE_MAX_CANDIDATES)
      scored = KnowledgeUnit.search(vec, domains: domains, limit: pool_n) # [[ku_id, dist], ...]
      return { data: [] } if scored.empty?

      dist_by_id = scored.to_h
      # Load KU rows in one query; keep cosine order from `scored`.
      by_id = KnowledgeUnit.where(ku_id: scored.map(&:first)).index_by(&:ku_id)
      ordered = scored.map { |ku_id, _| by_id[ku_id] }.compact

      kept = rerank(q, ordered, dist_by_id, lim)
      { data: kept.map { |ku| KuSerializer.to_cq_hash(ku) } }
    end

    EMBED_DIM = 384

    # An embedding we can safely serialize into a pgvector literal: a 384-length array
    # of finite numbers. A malformed vector (nil/NaN/Infinity element, wrong length)
    # is treated like an embed failure -> {data:[]}, never a pgvector 500.
    def valid_vector?(vec)
      vec.is_a?(Array) && vec.length == EMBED_DIM &&
        vec.all? { |f| f.is_a?(Numeric) && f.to_f.finite? }
    end

    # Judge rerank over full Candidate dicts; fail-soft to cosine order (top `lim`).
    def rerank(query, ordered_kus, dist_by_id, lim)
      candidates = ordered_kus.map do |ku|
        {
          id: ku.ku_id,
          summary: ku.summary.to_s,
          detail: ku.detail.to_s,
          action: ku.action.to_s,
          domains: Array(ku.domains),
          distance: dist_by_id[ku.ku_id].to_f,
        }
      end
      resp = MechanismsClient.judge(query: query, candidates: candidates, top_n: lim)
      # Judge unreachable or tripped its fail-safe -> trust cosine order.
      return ordered_kus.first(lim) unless resp.is_a?(Hash) && !resp["fail_safe"]

      # Judge spoke: map kept ids back to KUs in judge-rank order. An explicit
      # abstain (kept empty) is honest "nothing answers" -> empty result.
      by_id = ordered_kus.index_by(&:ku_id)
      Array(resp["kept"]).sort_by { |k| k["rank"].to_i }.map { |k| by_id[k["id"]] }.compact
    end
  end
end
