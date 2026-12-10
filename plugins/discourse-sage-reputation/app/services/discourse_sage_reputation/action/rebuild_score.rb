# frozen_string_literal: true

module ::DiscourseSageReputation
  module Action
    # Recomputes one (user, tag) rollup from the event ledger — the single
    # source of truth. Called after every signal and by the daily recompute
    # job, so it must be idempotent and safe to run on an empty ledger (which
    # leaves a zeroed row). After refreshing the score it re-evaluates the
    # automatic SME grant for that tag.
    class RebuildScore < Service::ActionBase
      option :user_id
      option :tag_id

      def call
        # Aggregate and upsert in one statement so concurrent rebuilds for the
        # same (user, tag) can't read-then-write stale totals over each other.
        DB.exec(<<~SQL, user_id:, tag_id:, now: Time.zone.now)
          INSERT INTO sage_reputation_scores
            (user_id, tag_id, score, event_count, last_event_at, created_at, updated_at)
          SELECT
            :user_id, :tag_id,
            COALESCE(SUM(points), 0), COUNT(*), MAX(created_at), :now, :now
          FROM sage_reputation_events
          WHERE user_id = :user_id AND tag_id = :tag_id
          ON CONFLICT (user_id, tag_id) DO UPDATE SET
            score = EXCLUDED.score,
            event_count = EXCLUDED.event_count,
            last_event_at = EXCLUDED.last_event_at,
            updated_at = EXCLUDED.updated_at
        SQL
        EvaluateExpertise.call(user_id:, tag_id:)
      end
    end
  end
end
