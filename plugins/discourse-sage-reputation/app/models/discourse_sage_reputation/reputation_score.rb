# frozen_string_literal: true

module ::DiscourseSageReputation
  # Per-(user, tag) rollup of the event ledger: current score, how many events
  # built it, and when the last one landed. Recomputed from ReputationEvent, so
  # it can always be rebuilt and never drifts permanently.
  class ReputationScore < ::ActiveRecord::Base
    self.table_name = "sage_reputation_scores"

    belongs_to :user
    belongs_to :tag

    validates :user_id, :tag_id, presence: true
    validates :score, :event_count, numericality: { only_integer: true }

    scope :for_tag, ->(tag) { where(tag_id: tag) }
    scope :ranked, -> { order(score: :desc) }
  end
end
