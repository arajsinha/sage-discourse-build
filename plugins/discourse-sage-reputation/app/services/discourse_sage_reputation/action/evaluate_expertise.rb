# frozen_string_literal: true

module ::DiscourseSageReputation
  module Action
    # Grants or revokes the AUTOMATIC SME record for one (user, tag) based on
    # whether the current tag score clears the threshold. Manual grants
    # (auto: false, granted by staff) are sticky — this never touches them.
    # Idempotent: safe to call on every score change.
    class EvaluateExpertise < Service::ActionBase
      option :user_id
      option :tag_id

      def call
        score = ReputationScore.find_by(user_id:, tag_id:)&.score.to_i
        existing = Expertise.find_by(user_id:, tag_id:)

        if score >= SiteSetting.sage_sme_threshold
          return if existing
          Expertise.create!(user_id:, tag_id:, auto: true)
        elsif existing&.auto?
          existing.destroy!
        end
      end
    end
  end
end
