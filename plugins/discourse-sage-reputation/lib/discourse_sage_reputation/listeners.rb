# frozen_string_literal: true

module ::DiscourseSageReputation
  # Translates the three human-vote signals into reputation events. Each handler
  # turns a signal into a recipient + reason + points, then RecordEvent fans it
  # out across the post's tags. Event registration lives in plugin.rb (per the
  # UsePluginInstanceOn convention); this module only holds the handler logic.
  #
  # post-voting emits no DiscourseEvent for a vote, so its model commit callbacks
  # are wired here via wire_votes. Only votes on a Post (an answer) count.
  module Listeners
    module_function

    def wire_votes
      return unless defined?(::PostVotingVote)

      ::PostVotingVote.after_commit(on: :create) do
        DiscourseSageReputation::Listeners.on_vote(self)
      end
      ::PostVotingVote.after_commit(on: :destroy) do
        DiscourseSageReputation::Listeners.on_vote(self, removed: true)
      end
    end

    # --- handlers ---

    def on_vote(vote, removed: false)
      return unless vote.votable_type == "Post"

      post = vote.votable
      return unless post

      up = vote.direction == "up"
      reason = up ? "vote_up" : "vote_down"
      points = up ? SiteSetting.sage_rep_points_vote_up : SiteSetting.sage_rep_points_vote_down
      record(
        post:,
        recipient_id: post.user_id,
        actor_id: vote.user_id,
        reason:,
        points:,
        source: vote,
        remove: removed,
      )
    end

    def on_solution(post, removed: false)
      return unless post

      record(
        post:,
        recipient_id: post.user_id,
        reason: "accepted",
        points: SiteSetting.sage_rep_points_accepted,
        source_type: "accepted_solution",
        source_id: post.id,
        remove: removed,
      )
    end

    # A reaction toggle may be an add or a remove; the event doesn't say which,
    # so we recompute from the post's current reaction state at handler time.
    def on_reaction(post, user)
      return unless post

      record(
        post:,
        recipient_id: post.user_id,
        actor_id: user&.id,
        reason: "reaction",
        points: SiteSetting.sage_rep_points_reaction,
        source_type: "post_reaction",
        source_id: post.id,
        remove: !post.reactions.exists?,
      )
    end

    def on_post_destroyed(post)
      return unless post

      Action::PurgePost.call(post_id: post.id)
    end

    def record(
      post:,
      recipient_id:,
      reason:,
      points:,
      actor_id: nil,
      source: nil,
      source_type: nil,
      source_id: nil,
      remove: false
    )
      return unless recipient_id
      # No reputation from your own vote or reaction — the cheapest self-promotion
      # to close. Ring voting between accounts is left to core's existing
      # anti-gaming; this only blocks the trivial self-credit.
      return if actor_id && actor_id == recipient_id

      RecordEvent.call(
        params: {
          recipient_id:,
          post_id: post.id,
          reason:,
          points:,
          source_type: source_type || source.class.name,
          source_id: source_id || source&.id,
        },
        options: {
          remove:,
        },
      )
    end
  end
end
