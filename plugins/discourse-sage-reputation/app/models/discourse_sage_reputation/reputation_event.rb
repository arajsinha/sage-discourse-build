# frozen_string_literal: true

module ::DiscourseSageReputation
  # Append-only ledger: one row per scoring signal (a vote, an accept, a
  # reaction), already attributed to a user and a tag. Votes get retracted and
  # posts get deleted, so the rollup is rebuilt from these rows — never mutated
  # in place. The unique index on (source_type, source_id, reason, user_id)
  # makes a replayed signal a no-op.
  class ReputationEvent < ::ActiveRecord::Base
    self.table_name = "sage_reputation_events"

    REASONS = %w[vote_up vote_down accepted reaction].freeze

    belongs_to :user
    belongs_to :tag

    validates :user_id, :tag_id, :points, :source_type, :source_id, presence: true
    validates :reason, inclusion: { in: REASONS }

    scope :for_user, ->(user) { where(user_id: user) }
    scope :for_tag, ->(tag) { where(tag_id: tag) }
  end
end
