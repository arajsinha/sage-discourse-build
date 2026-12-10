import { trustHTML } from "@ember/template";
import { settings, themePrefix } from "virtual:theme";
import { i18n } from "discourse-i18n";

// Dark "Community Spotlight" band: three cards from the spotlight_cards
// objects setting (title, description, gradient). Template-only — no state.
function spotlightCards() {
  return (settings.spotlight_cards || []).map((c) => ({
    ...c,
    imgStyle: c.gradient ? trustHTML(`background:${c.gradient}`) : null,
  }));
}

export default <template>
  <section class="homepage-spotlight">
    <h2>{{i18n (themePrefix "sage.sections.spotlight")}}</h2>
    <div class="homepage-spotlight__cards">
      {{#each (spotlightCards) as |card|}}
        <a class="homepage-spotlight__card" href={{card.url}}>
          <div class="img" style={{card.imgStyle}}></div>
          <h3>{{card.title}}</h3>
          <p>{{card.description}}</p>
        </a>
      {{/each}}
    </div>
  </section>
</template>
