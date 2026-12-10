import bodyClass from "discourse/helpers/body-class";
import SageActivityRail from "./sage-activity-rail.gjs";
import SageContributors from "./sage-contributors.gjs";
import SageDomains from "./sage-domains.gjs";
import SageHero from "./sage-hero.gjs";
import SageRecent from "./sage-recent.gjs";
import SageTrending from "./sage-trending.gjs";

export default <template>
  {{bodyClass "sage-homepage"}}
  <div class="sage-home">
    <section class="sage-home__hero-band">
      <SageHero />
      <SageActivityRail />
    </section>

    <section class="sage-home__domains-row">
      <SageDomains />
    </section>

    <section class="sage-home__three-col-band">
      <SageTrending />
      <SageRecent />
      <SageContributors />
    </section>
  </div>
</template>
