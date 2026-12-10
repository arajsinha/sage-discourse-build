# frozen_string_literal: true

module ::DiscourseSage
  # Reconstructs cq's NESTED knowledge-unit envelope from the flat
  # sage_knowledge_units columns, so the agent MCP client's `_slim_unit` parser
  # (which reads u["insight"]/["extensions"]/["evidence"]) works unchanged when the
  # MCP server is later re-pointed from cq to this endpoint — a pure URL swap.
  #
  # Field map (cq _slim_unit key <- Discourse column):
  #   id                 <- ku_id
  #   insight.summary    <- summary      insight.detail <- detail   insight.action <- action
  #   domains            <- domains
  #   evidence.confidence<- confidence
  #   extensions.okf:source_id <- so_id        okf:accepted <- so_accepted
  #   extensions.okf:score     <- so_score     okf:views    <- so_views
  #   extensions.okf:url       <- Discourse topic permalink (/t/<topic_id>)
  # Governance (effective_confidence/freshness/contested/verification) is DERIVED via
  # MechanismsClient.confidence; on failure it falls soft to the stored confidence.
  module KuSerializer
    module_function

    def to_cq_hash(ku)
      gov = MechanismsClient.confidence(ku) || {}
      {
        "id" => ku.ku_id,
        "domains" => Array(ku.domains),
        "insight" => {
          "summary" => ku.summary,
          "detail" => ku.detail,
          "action" => ku.action,
        },
        "evidence" => {
          "confidence" => ku.confidence,
        },
        "extensions" => {
          "okf:url" => source_url(ku),
          "okf:source_id" => ku.so_id,
          "okf:accepted" => ku.so_accepted,
          "okf:score" => ku.so_score,
          "okf:views" => ku.so_views,
          "sage:question_id" => ku.topic_id,
        }.compact,
        # Two-axis sibling keys (flat best-first list: every result is primary).
        "question_id" => ku.topic_id,
        "question_title" => ku.try(:topic)&.title,
        "is_primary" => true,
        # Read-time governance signals (advisory; raw confidence stays in evidence).
        "effective_confidence" => gov["effective"] || gov["effective_confidence"] || ku.confidence,
        "freshness" => gov["freshness"],
        "contested" => gov["contested"],
        "verification" => gov["verification"],
      }
    end

    # Permalink to where the KU lives now. Native forum KUs -> Discourse topic URL;
    # a KU with no topic yet (pending) -> nil.
    def source_url(ku)
      return nil if ku.topic_id.nil?
      "#{Discourse.base_url}/t/#{ku.topic_id}"
    end
  end
end
