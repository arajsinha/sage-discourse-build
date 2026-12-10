# frozen_string_literal: true

module ::Jobs
  # Nightly self-heal for the reputation ledger. The per-signal path keeps
  # rollups current as votes/accepts/reactions arrive, but it can't see a topic
  # being re-tagged after the fact: an event keeps its old tag_id, so the author
  # stays "expert" in a tag the topic no longer carries. This job drops those
  # orphaned events, then rebuilds every affected rollup (which re-evaluates the
  # automatic SME grant), so a retag loses its stale expertise within a day.
  class SageRecomputeReputation < ::Jobs::Scheduled
    every 1.day

    cluster_concurrency 1

    def execute(_args = {})
      return unless SiteSetting.sage_reputation_enabled

      affected = delete_orphaned_events
      rebuild(affected)
    end

    private

    # An event is orphaned when its post's topic no longer carries its tag.
    # Returns the (user_id, tag_id) pairs touched, so only those rollups rebuild.
    def delete_orphaned_events
      DB.query(<<~SQL).map { |r| [r.user_id, r.tag_id] }
        DELETE FROM sage_reputation_events e
        USING posts p
        WHERE e.post_id = p.id
          AND NOT EXISTS (
            SELECT 1 FROM topic_tags tt
            WHERE tt.topic_id = p.topic_id AND tt.tag_id = e.tag_id
          )
        RETURNING e.user_id, e.tag_id
      SQL
    end

    def rebuild(pairs)
      pairs.uniq.each do |user_id, tag_id|
        DiscourseSageReputation::Action::RebuildScore.call(user_id:, tag_id:)
      end
    end
  end
end
