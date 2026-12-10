# frozen_string_literal: true
module ::DiscourseSage
  # vector(384) per KU; HNSW cosine index. Used for "Related" (item 2) via pgvector <=>.
  #
  # NOTE: despite the column name, `sage_ku_embeddings.ku_id` is a BIGINT holding the
  # knowledge unit's numeric PK (= sage_knowledge_units.id), NOT the text ku_id
  # ("ku_<hex>"). So we resolve the caller's text ku_id -> numeric id, query embeddings
  # by that id, then map the neighbour ids back to their text ku_ids for the caller.
  class KuEmbedding < ::ActiveRecord::Base
    self.table_name = "sage_ku_embeddings"
    self.primary_key = "ku_id"

    # Nearest neighbours by cosine distance, excluding self. Takes the text ku_id
    # ("ku_<hex>") and returns [[text_ku_id, distance], ...].
    def self.related(ku_id, limit: 5)
      sql = <<~SQL
        SELECT k2.ku_id AS ku_id, (e1.embedding <=> e2.embedding) AS dist
        FROM sage_knowledge_units k1
        JOIN sage_ku_embeddings e1 ON e1.ku_id = k1.id
        JOIN sage_ku_embeddings e2 ON e2.ku_id <> k1.id
        JOIN sage_knowledge_units k2 ON k2.id = e2.ku_id
        WHERE k1.ku_id = :id
        ORDER BY e1.embedding <=> e2.embedding ASC
        LIMIT :lim
      SQL
      ::DB.query(sql, id: ku_id, lim: limit).map { |r| [r.ku_id, r.dist] }
    end
  end
end
