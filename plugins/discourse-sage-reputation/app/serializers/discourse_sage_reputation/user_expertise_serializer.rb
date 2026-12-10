# frozen_string_literal: true

module ::DiscourseSageReputation
  # One tag a user is an expert in, with the score behind it. Used by the
  # by-user endpoint and the profile expertise section.
  class UserExpertiseSerializer < ApplicationSerializer
    attributes :tag_id, :tag_name, :auto, :score

    def tag_name
      object.tag.name
    end

    def auto
      object.auto
    end

    def score
      @options[:scores]&.dig(object.tag_id)
    end
  end
end
