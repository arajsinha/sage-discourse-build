# frozen_string_literal: true
module ::DiscourseSage
  # One row per KU (an answer), linked to a Discourse post + topic.
  # Table created by contracts/schema.sql. Columns: ku_id, kind, post_id, topic_id,
  # created_by_user_id, status, scope_tier, trust_tier, confidence, confirmations,
  # summary, detail, action, domains[], languages[], frameworks[], pattern,
  # evidence_list(jsonb), last_evidence_at, so_id, so_score, so_accepted, so_views,
  # last_confirmed_at, last_decay_at, superseded_by_id, supersedes_id.
  class KnowledgeUnit < ::ActiveRecord::Base
    self.table_name = "sage_knowledge_units"
    belongs_to :post, optional: true
    belongs_to :topic, optional: true
    has_one :embedding, class_name: "DiscourseSage::KuEmbedding", foreign_key: :ku_id
    has_many :events, class_name: "DiscourseSage::KuEvent", foreign_key: :ku_id

    def self.for_post(post_id)
      find_by(post_id: post_id)
    end

    def self.for_topic(topic_id)
      where(topic_id: topic_id).order(so_accepted: :desc, so_score: :desc)
    end

    # Agent search: nearest active, non-superseded KUs to a query vector, by cosine
    # distance ascending. Ported 1:1 from cq's freetext queries (sap_cq_ext
    # retrieval/pgvector.py): global + optional domain filter. `query_vec` is an
    # Array<Float>(384). Returns [[text_ku_id, distance], ...] nearest first.
    #
    # pgvector rule: the vector literal is INTERPOLATED into the SQL ('[...]'::vector),
    # not bound — binding casts text->vector too late and errors. query_vec is our own
    # float array (never user text), serialized to the numeric literal form, so there is
    # no injection surface. Non-vector args stay bound.
    #
    # Parity note (P1): cq hides superseded via a JSONB probe on its `data` blob; the
    # Discourse table has a real `superseded_by_id` column, so we filter on that +
    # status='active' (cq uses status='approved'). Verify same hidden set at parity time.
    def self.search(query_vec, domains: nil, limit: 20)
      literal = "[" + query_vec.map { |f| Float(f).to_s }.join(",") + "]"
      domain_clause = ""
      args = { lim: limit }
      if domains && !domains.empty?
        domain_clause = "AND k.domains && ARRAY[:domains]::varchar[]"
        args[:domains] = domains
      end
      sql = <<~SQL
        SELECT k.ku_id AS ku_id, (e.embedding <=> '#{literal}'::vector) AS dist
        FROM sage_knowledge_units k
        JOIN sage_ku_embeddings e ON e.ku_id = k.id
        WHERE k.status = 'active' AND k.superseded_by_id IS NULL
        #{domain_clause}
        ORDER BY e.embedding <=> '#{literal}'::vector ASC
        LIMIT :lim
      SQL
      ::DB.query(sql, args).map { |r| [r.ku_id, r.dist] }
    end
  end
end
