# frozen_string_literal: true

module ::DiscourseSageReputation
  # Records (or reverses) one reputation signal against every tag on the post's
  # topic, then refreshes each affected rollup.
  #
  # A signal is identified by (source_type, source_id, reason, recipient). On
  # arrival we insert one ledger row per tag; the unique index makes a replay a
  # no-op. On reversal (`remove: true`) we delete those same rows, so a retracted
  # vote or un-accept cleanly drops the score instead of stacking a negative row
  # that a later re-vote couldn't offset. The per-day cap bounds positive
  # vote-sourced points per user per day, mirroring Stack Overflow.
  #
  # Called from event hooks with plain ids — the signal already happened, so
  # there is no acting user to authorize.
  class RecordEvent
    include Service::Base

    options { attribute :remove, :boolean, default: false }

    params do
      attribute :recipient_id, :integer
      attribute :post_id, :integer
      attribute :reason, :string
      attribute :points, :integer
      attribute :source_type, :string
      attribute :source_id, :integer

      validates :recipient_id, :post_id, :source_type, :source_id, presence: true
      validates :reason, inclusion: { in: ReputationEvent::REASONS }
    end

    model :post
    model :tags
    policy :under_daily_cap

    transaction do
      step :apply_to_ledger
      step :refresh_scores
    end

    private

    def fetch_post(params:)
      Post.find_by(id: params.post_id)
    end

    def fetch_tags(post:)
      post.topic&.tags.to_a
    end

    # Only vote points count toward the daily cap. Accepted answers (like SO
    # bounties) are exempt, so a prolific day of upvotes never blocks credit for
    # a solution. Non-positive and removal signals never hit the cap.
    def under_daily_cap(params:, options:)
      return true if options.remove || params.points <= 0 || params.reason != "vote_up"

      spent_today =
        ReputationEvent
          .where(user_id: params.recipient_id, reason: %w[vote_up])
          .where("points > 0 AND created_at >= ?", Time.zone.now.beginning_of_day)
          .sum(:points)
      spent_today < SiteSetting.sage_rep_daily_cap
    end

    def apply_to_ledger(params:, tags:, options:)
      tags.each do |tag|
        identity = {
          user_id: params.recipient_id,
          tag_id: tag.id,
          reason: params.reason,
          source_type: params.source_type,
          source_id: params.source_id,
        }

        if options.remove
          ReputationEvent.where(identity).delete_all
        else
          # insert_all with unique_by ignores a conflicting row, so a replayed
          # signal is a true no-op (no SELECT-then-INSERT race, no exception).
          ReputationEvent.insert_all(
            [identity.merge(post_id: params.post_id, points: params.points, created_at: Time.zone.now)],
            unique_by: :idx_sage_rep_events_source_uniq,
          )
        end
      end
    end

    def refresh_scores(params:, tags:)
      tags.each { |tag| Action::RebuildScore.call(user_id: params.recipient_id, tag_id: tag.id) }
    end
  end
end
