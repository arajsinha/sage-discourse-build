# frozen_string_literal: true

module ::DiscourseSageReputation
  module Action
    # Removes every reputation event tied to a post and rebuilds the affected
    # (user, tag) rollups. Used when a post is destroyed so its author keeps no
    # phantom reputation. Rebuilding re-evaluates SME grants, so an author who
    # drops below the threshold loses the automatic grant.
    class PurgePost < Service::ActionBase
      option :post_id

      def call
        affected = ReputationEvent.where(post_id:).pluck(:user_id, :tag_id).uniq
        ReputationEvent.where(post_id:).delete_all
        affected.each { |user_id, tag_id| RebuildScore.call(user_id:, tag_id:) }
      end
    end
  end
end
