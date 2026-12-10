import { settings } from "virtual:theme";
import SageKnowledgeWave from "./sage-knowledge-wave.gjs";
import SageSearch from "./sage-search.gjs";
import SageStatStrip from "./sage-stat-strip.gjs";

/** Returns the hero_title without its last word. */
function titleHead() {
  const parts = (settings.hero_title || "").trim().split(" ");
  return parts.slice(0, -1).join(" ");
}

/** Returns the last word of hero_title (highlighted in the headline). */
function titleTail() {
  const parts = (settings.hero_title || "").trim().split(" ");
  return parts[parts.length - 1] || "";
}

export default <template>
  <section class="sage-hero" ...attributes>
    <div class="sage-hero__inner">
      <h1 class="sage-hero__heading">
        {{titleHead}}
        <span class="sage-hero__highlight">{{titleTail}}</span>
      </h1>
      {{#if settings.hero_subtitle}}
        <p class="sage-hero__subtitle">{{settings.hero_subtitle}}</p>
      {{/if}}
      {{#if settings.hero_tagline}}
        <p class="sage-hero__tagline">{{settings.hero_tagline}}</p>
      {{/if}}
    </div>

    <SageKnowledgeWave />
    <SageStatStrip />
    <SageSearch />
  </section>
</template>
