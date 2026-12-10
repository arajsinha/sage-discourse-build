# frozen_string_literal: true

module ::DiscourseSageReputation
  # A user is a subject-matter expert for a tag. `auto` distinguishes a grant
  # the threshold job made (revocable when the score drops) from a staff grant
  # (`granted_by_id` set, sticky). `granted_by` may reference a since-deleted
  # staff user, so the association tolerates soft-deleted records.
  class Expertise < ::ActiveRecord::Base
    self.table_name = "sage_expertise"

    belongs_to :user
    belongs_to :tag
    belongs_to :granted_by, -> { with_deleted }, class_name: "User", optional: true

    validates :user_id, :tag_id, presence: true
    validates :user_id, uniqueness: { scope: :tag_id }

    scope :for_tag, ->(tag) { where(tag_id: tag) }
    scope :for_user, ->(user) { where(user_id: user) }
    scope :automatic, -> { where(auto: true) }
    scope :manual, -> { where(auto: false) }
  end
end
