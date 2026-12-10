import { ajax } from "discourse/lib/ajax";
import { popupAjaxError } from "discourse/lib/ajax-error";
import DiscourseRoute from "discourse/routes/discourse";

// Fetches the staff-only agent-vs-human usage analytics from the backend endpoint
// GET /sage/analytics?window_days=30. The endpoint is StaffConstraint-gated server
// side; this route lives under the admin tree so only staff reach it client side.
export default class AdminPluginsSageAnalyticsRoute extends DiscourseRoute {
  queryParams = {
    window_days: { refreshModel: true },
  };

  async model(params) {
    const windowDays = parseInt(params.window_days, 10) || 30;
    try {
      return await ajax("/sage/analytics.json", {
        data: { window_days: windowDays },
      });
    } catch (error) {
      popupAjaxError(error);
      // Return an empty-but-shaped payload so the template still renders.
      return {
        window_days: windowDays,
        agent: { retrieval: 0, accepted: 0, applied: 0, rejected: 0 },
        human: { retrieval: 0, accepted: 0, applied: 0, rejected: 0 },
        totals: {},
        _error: true,
      };
    }
  }
}
