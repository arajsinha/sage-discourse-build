# frozen_string_literal: true
module ::DiscourseSage
  # Append-only event log (proposed/approved/confirmed/flagged/superseded/hidden/restored).
  # Item 4 writes events here and derives analytics (agent vs human acceptance) from it.
  class KuEvent < ::ActiveRecord::Base
    self.table_name = "sage_ku_events"
    belongs_to :knowledge_unit, class_name: "DiscourseSage::KnowledgeUnit", foreign_key: :ku_id, optional: true
  end
end
