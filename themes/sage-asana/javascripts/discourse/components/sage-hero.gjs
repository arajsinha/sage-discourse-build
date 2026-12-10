import { settings, themePrefix } from "virtual:theme";
import icon from "discourse/helpers/d-icon";
import { i18n } from "discourse-i18n";

// Owl hero band for the SAGE community homepage. Owl background image + scrim
// set in stylesheets/_homepage.scss (.sage-hero). Left-aligned title with a
// lighter-violet highlight on the final word, subtitle, and a search pill.
// Title/subtitle come from theme settings so an admin can retune copy.
function titleHead() {
  const parts = (settings.hero_title || "").trim().split(" ");
  return parts.slice(0, -1).join(" ");
}

function titleTail() {
  const parts = (settings.hero_title || "").trim().split(" ");
  return parts[parts.length - 1] || "";
}

export default <template>
  <section class="sage-hero">
    <div class="sage-hero__inner">
      <h1>
        {{titleHead}}
        <span class="sage-hero__highlight">{{titleTail}}</span>
      </h1>
      {{#if settings.hero_subtitle}}
        <p class="sage-hero__subtitle">{{settings.hero_subtitle}}</p>
      {{/if}}
      <a href="/search" class="sage-hero__search">
        {{icon "magnifying-glass"}}
        <span>{{i18n (themePrefix "sage.hero.search")}}</span>
      </a>
    </div>
  </section>
</template>
