# frozen_string_literal: true

module ::DiscourseSageReputation
  class ExpertsController < ::ApplicationController
    requires_plugin PLUGIN_NAME

    before_action :ensure_logged_in, only: %i[grant revoke]

    # Serves the Ember app shell so the client leaderboard route cold-loads and
    # survives a refresh; the client route fetches its own data via the JSON
    # endpoints below.
    def page
      render "default/empty"
    end

    def by_tag
      tag = Tag.find_by(name: params[:tag_name])
      raise Discourse::NotFound unless tag

      experts = Expertise.for_tag(tag).includes(:user)
      scores = ReputationScore.for_tag(tag).pluck(:user_id, :score).to_h

      render_json_dump(experts: serialize_data(experts, ExpertSerializer, scores:))
    end

    def by_user
      user = fetch_user_from_params
      raise Discourse::NotFound unless guardian.can_see_profile?(user)

      expertise = Expertise.for_user(user).includes(:tag)
      scores = ReputationScore.where(user_id: user.id).pluck(:tag_id, :score).to_h

      render_json_dump(expertise: serialize_data(expertise, UserExpertiseSerializer, scores:))
    end

    def leaderboard
      tag = Tag.find_by(name: params[:tag_name])
      raise Discourse::NotFound unless tag

      limit = params.fetch(:limit, 20).to_i.clamp(1, 100)
      scores = ReputationScore.for_tag(tag).ranked.includes(:user).limit(limit)

      render_json_dump(
        leaderboard:
          scores.map { |s| { user_id: s.user_id, username: s.user.username, score: s.score } },
      )
    end

    def grant
      GrantExpertise.call(service_params) do
        on_success { render(json: success_json, status: :created) }
        on_failed_policy(:can_manage_expertise) { raise Discourse::InvalidAccess }
        on_model_not_found(:user) { raise Discourse::NotFound }
        on_model_not_found(:tag) { raise Discourse::NotFound }
        on_failed_contract { |contract| render_json_error(contract.errors.full_messages) }
      end
    end

    def revoke
      RevokeExpertise.call(service_params) do
        on_success { head :no_content }
        on_failed_policy(:can_manage_expertise) { raise Discourse::InvalidAccess }
        on_failed_contract { |contract| render_json_error(contract.errors.full_messages) }
      end
    end
  end
end
