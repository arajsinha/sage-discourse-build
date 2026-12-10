import bodyClass from "discourse/helpers/body-class";
import SageConversations from "./sage-conversations.gjs";
import SageHero from "./sage-hero.gjs";
import SageHighlights from "./sage-highlights.gjs";
import SageSpotlight from "./sage-spotlight.gjs";

// Homepage composition (prototype order). The pre-footer + footer render
// separately via the below-footer outlet. bodyClass lets partials scope to the
// custom homepage when needed.
export default <template>
  {{bodyClass "sage-homepage"}}
  <SageHero />
  <div class="homepage-content">
    <SageConversations />
    <SageHighlights />
    <SageSpotlight />
  </div>
</template>
