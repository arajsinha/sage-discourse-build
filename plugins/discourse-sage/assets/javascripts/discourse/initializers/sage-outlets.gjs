import { apiInitializer } from "discourse/lib/api";
import SageCardStanding from "../components/sage/card-standing.gjs";
import SageKnowledgePanel from "../components/sage/knowledge-panel.gjs";
import SageProfileStanding from "../components/sage/profile-standing.gjs";

// Wire the SAGE front-end components into theme-independent plugin outlets.
// renderInOutlet is additive (it does NOT replace the outlet's default content),
// which keeps us from colliding with Roshan's theming work on the same surfaces.
// Each component defines static shouldRender so it only appears when its backing
// serializer data (post.sage_panel / user.sage_profile) is present.
export default apiInitializer((api) => {
  // Item 1 — KU "Knowledge at a glance" card, rendered after the post content
  // (post-links sits immediately after the cooked answer, inside the post body).
  api.renderInOutlet("post-links", SageKnowledgePanel);

  // Item 2 — "SAP SO Standing" section on the user profile page.
  api.renderInOutlet("user-profile-secondary", SageProfileStanding);

  // Item 2 (bonus) — compact reputation chip on the user hover-card.
  api.renderInOutlet("user-card-metadata", SageCardStanding);
});
