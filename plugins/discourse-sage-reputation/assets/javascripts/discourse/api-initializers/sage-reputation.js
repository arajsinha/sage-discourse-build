import { apiInitializer } from "discourse/lib/api";
import SageAskAnExpert from "../components/sage-ask-an-expert.gjs";
import SageExpertBadge from "../components/sage-expert-badge.gjs";

export default apiInitializer((api) => {
  const siteSettings = api.container.lookup("service:site-settings");
  if (!siteSettings.sage_reputation_enabled) {
    return;
  }

  if (siteSettings.sage_sme_show_badges) {
    api.renderInOutlet("post-avatar-flair", SageExpertBadge);
  }

  if (siteSettings.sage_sme_show_topic_rail) {
    api.renderInOutlet("topic-above-post-stream", SageAskAnExpert);
  }
});
