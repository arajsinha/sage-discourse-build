# frozen_string_literal: true

module ::DiscourseSageReputation
  # Manually grants subject-matter-expert status to a user for a tag. Staff
  # action, recorded with the acting user so a manual grant is distinguishable
  # from an automatic one and never revoked by the threshold job. Idempotent:
  # re-granting is a no-op that leaves the existing record.
  class GrantExpertise
    include Service::Base

    params do
      attribute :user_id, :integer
      attribute :tag_id, :integer

      validates :user_id, presence: true
      validates :tag_id, presence: true
    end

    model :user
    model :tag
    policy :can_manage_expertise

    step :grant

    private

    def fetch_user(params:)
      User.find_by(id: params.user_id)
    end

    def fetch_tag(params:)
      Tag.find_by(id: params.tag_id)
    end

    def can_manage_expertise(guardian:)
      guardian.is_staff?
    end

    def grant(user:, tag:, guardian:)
      Expertise.create_with(auto: false, granted_by_id: guardian.user.id).find_or_create_by!(
        user_id: user.id,
        tag_id: tag.id,
      )
    end
  end
end
