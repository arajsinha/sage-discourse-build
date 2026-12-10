# frozen_string_literal: true

module ::DiscourseSage
  # Public, read-only leaderboard endpoint for the custom community homepage.
  # GET /sage/contributors(.json)?limit=5
  #
  # Returns the top contributors ranked by imported SO reputation. Unlike the
  # staff-only analytics endpoint, this is public aggregate data (no per-user
  # private fields), so it is anonymous-cacheable via discourse_expires_in.
  class ContributorsController < ::ApplicationController
    requires_plugin ::DiscourseSage::PLUGIN_NAME

    # Allow plain .json / non-XHR requests and skip the logged-in preload.
    skip_before_action :check_xhr, :preload_json

    def index
      # Anonymous requests are cached for 5 minutes; logged-in users bypass.
      discourse_expires_in 5.minutes

      limit = params[:limit].presence&.to_i || DiscourseSage::Contributors::DEFAULT_LIMIT

      render json: { contributors: DiscourseSage::Contributors.top(limit) }
    end
  end
end
