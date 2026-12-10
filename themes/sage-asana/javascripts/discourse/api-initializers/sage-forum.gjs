import { themePrefix } from "virtual:theme";
import { apiInitializer } from "discourse/lib/api";
import { i18n } from "discourse-i18n";
import SageFooter from "../components/sage-footer.gjs";
import SageHomepage from "../components/sage-homepage.gjs";
import SageLogo from "../components/sage-logo.gjs";
import SageTopicStats from "../components/sage-topic-stats.gjs";

// The homepage mounts in the custom-homepage outlet (routed by the
// custom_homepage modifier). The full-width pre-footer + footer mount in the
// application-level below-footer outlet so they render site-wide. The topic
// stats strip mounts above the topic footer buttons.
export default apiInitializer((api) => {
  api.renderInOutlet("custom-homepage", SageHomepage);
  api.renderInOutlet("below-footer", SageFooter);
  api.renderInOutlet("home-logo-contents", SageLogo);
  api.renderInOutlet("topic-above-footer-buttons", SageTopicStats);

  // "/" is the welcome page (custom homepage); this links back to it.
  api.addCommunitySectionLink(
    (BaseSectionLink) =>
      class extends BaseSectionLink {
        get name() {
          return "welcome";
        }

        get href() {
          return "/";
        }

        get prefixValue() {
          return "hand";
        }

        get text() {
          return i18n(themePrefix("sage.sidebar.welcome"));
        }

        get title() {
          return this.text;
        }

        get currentWhen() {
          return this.router.currentRouteName === "discovery.custom";
        }
      }
  );
});
