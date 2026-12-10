# frozen_string_literal: true

module ::DiscourseSageReputation
  # Manually revokes a user's subject-matter-expert status for a tag. Staff
  # action. Idempotent: revoking a grant that isn't there succeeds as a no-op.
  # Removes the record whether it was granted manually or automatically — a
  # staff revoke is final (the threshold job won't re-grant until the score
  # changes again).
  class RevokeExpertise
    include Service::Base

    params do
      attribute :user_id, :integer
      attribute :tag_id, :integer

      validates :user_id, presence: true
      validates :tag_id, presence: true
    end

    policy :can_manage_expertise

    step :revoke

    private

    def can_manage_expertise(guardian:)
      guardian.is_staff?
    end

    def revoke(params:)
      Expertise.where(user_id: params.user_id, tag_id: params.tag_id).destroy_all
    end
  end
end
