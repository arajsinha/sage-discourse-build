# frozen_string_literal: true

module ::DiscourseSage
  # Staff-only endpoint that returns the derived agent-vs-human usage analytics.
  # GET /sage/analytics(.json)?window_days=30
  #
  # Inherits Admin::AdminController, so it already enforces a logged-in staff user
  # (ensure_logged_in + ensure_staff). We additionally re-assert staff via the
  # guardian as the task spec requests, and the route is wrapped in StaffConstraint.
  class AnalyticsController < ::Admin::AdminController
    requires_plugin ::DiscourseSage::PLUGIN_NAME

    def index
      raise Discourse::InvalidAccess.new unless guardian.is_staff?

      window_days = params[:window_days].presence&.to_i || 30
      window_days = 30 if window_days <= 0

      render json: ::DiscourseSage::Analytics.summary(window_days: window_days)
    end
  end
end
