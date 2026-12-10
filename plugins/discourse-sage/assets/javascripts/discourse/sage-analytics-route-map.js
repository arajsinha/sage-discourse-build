export default {
  // Mounts the SAGE analytics view under the admin plugins area. Reachable at
  // /admin/plugins/sage-analytics (staff-gated by the admin route tree). Note: to
  // surface it in the admin plugin nav sidebar, the backend must add one line —
  // `add_admin_route "sage.analytics.title", "sage-analytics"` in plugin.rb — which
  // is intentionally NOT done here (this workstream is front-end/additive only).
  resource: "admin.adminPlugins",
  path: "/plugins",
  map() {
    this.route("sage-analytics", { path: "sage-analytics" });
  },
};
