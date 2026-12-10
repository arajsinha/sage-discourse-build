# frozen_string_literal: true

module ::DiscourseSageReputation
  # One SME entry for a tag: the expert user plus how the grant was made.
  class ExpertSerializer < ApplicationSerializer
    attributes :user_id, :username, :auto, :score

    def username
      object.user.username
    end

    def auto
      object.auto
    end

    # Score is pre-loaded per expert by the controller to avoid an N+1; falls
    # back to nil when a score row hasn't been built yet (manual grant).
    def score
      @options[:scores]&.dig(object.user_id)
    end
  end
end
