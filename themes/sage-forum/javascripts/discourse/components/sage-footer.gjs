import { settings } from "virtual:theme";
import dIcon from "discourse/ui-kit/helpers/d-icon";

// Full-width pre-footer + footer, rendered site-wide via the below-footer
// outlet. Pre-footer cards and footer columns come from objects settings.
// Template-only — no state.
function prefooterCards() {
  return settings.prefooter_cards || [];
}

function footerColumns() {
  return settings.footer_columns || [];
}

export default <template>
  <section class="prefooter">
    <div class="prefooter__container">
      <h2>{{settings.prefooter_heading}}</h2>
      <div class="prefooter__support-row">
        {{#each (prefooterCards) as |card|}}
          <a class="support-card" href={{card.url}}>
            <div class="txt">
              <h3>{{card.title}}</h3>
              <p>{{card.description}}</p>
            </div>
            <span class="sage-arrow">{{dIcon "arrow-right"}}</span>
          </a>
        {{/each}}
      </div>
    </div>
  </section>

  <footer class="sage-footer">
    <div class="sage-footer__inner">
      <div class="sage-footer__cols">
        <div><span class="sage-mark"><i></i></span></div>
        {{#each (footerColumns) as |column|}}
          <div>
            <h4>{{column.heading}}</h4>
            {{#each column.links as |link|}}
              <a href={{link.url}}>{{link.label}}</a>
            {{/each}}
          </div>
        {{/each}}
      </div>
      <div class="sage-footer__bottom">
        <span>{{settings.footer_copyright}}</span>
      </div>
    </div>
  </footer>
</template>
