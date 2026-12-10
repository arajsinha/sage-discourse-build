import Component from "@glimmer/component";
import { htmlSafe } from "@ember/template";
import icon from "discourse/ui-kit/helpers/d-icon";
import { i18n } from "discourse-i18n";

// SAGE "Knowledge at a glance" card.
//
// Rendered additively (via api.renderInOutlet on a post outlet) for any post that
// carries `post.sage_panel`. The panel hash is produced by the backend serializer
// (DiscourseSage::KnowledgePanel.for_ku) and is the ONLY data contract this
// component binds to:
//
//   { type, confidence, effective_confidence, freshness, tier, verifiers,
//     contested, so_score, so_accepted, related: [{ topic_id, title }] }
//
// present only on KU posts, nil otherwise. We never call the backend ourselves.
export default class SageKnowledgePanel extends Component {
  // Only render when the serializer attached a panel. shouldRender receives the
  // outletArgs directly (args.post), matching current Discourse post-outlet usage.
  static shouldRender(args) {
    return !!(args.post && args.post.sage_panel);
  }

  get panel() {
    return this.args.outletArgs.post.sage_panel;
  }

  // effective_confidence/confidence are 0..1 floats; show as whole-number percent.
  get effectivePercent() {
    const v = this.panel.effective_confidence;
    return v == null ? null : Math.round(v * 100);
  }

  get storedPercent() {
    const v = this.panel.confidence;
    return v == null ? null : Math.round(v * 100);
  }

  // Width for the confidence meter fill (0..100).
  get meterStyle() {
    const p = this.effectivePercent ?? 0;
    return htmlSafe(`width: ${Math.max(0, Math.min(100, p))}%`);
  }

  get freshness() {
    return this.panel.freshness; // "fresh" | "aging" | "stale" | null
  }

  get freshnessLabel() {
    const f = this.freshness;
    if (f !== "fresh" && f !== "aging" && f !== "stale") {
      return null;
    }
    return i18n(`sage.freshness.${f}`);
  }

  get tier() {
    return this.panel.tier;
  }

  get hasSoScore() {
    return this.panel.so_score != null;
  }

  get verifiers() {
    return this.panel.verifiers; // int | null
  }

  get hasVerifiers() {
    return this.verifiers != null && this.verifiers > 0;
  }

  get related() {
    return this.panel.related || [];
  }

  get hasRelated() {
    return this.related.length > 0;
  }

  <template>
    <section class="sage-ku-panel" aria-label={{i18n "sage.panel_title"}}>
      <header class="sage-ku-panel__header">
        {{icon "circle-info"}}
        <h3 class="sage-ku-panel__title">{{i18n "sage.panel_title"}}</h3>
        {{#if this.panel.type}}
          <span class="sage-ku-panel__type">{{this.panel.type}}</span>
        {{/if}}
      </header>

      <div class="sage-ku-panel__confidence">
        {{#if this.effectivePercent}}
          <div class="sage-ku-panel__confidence-number">
            <span class="sage-ku-panel__confidence-value">
              {{this.effectivePercent}}<span
                class="sage-ku-panel__confidence-unit"
              >%</span>
            </span>
            <span class="sage-ku-panel__confidence-label">
              {{i18n "sage.effective_confidence"}}
            </span>
          </div>
          <div class="sage-ku-panel__meter" aria-hidden="true">
            <div class="sage-ku-panel__meter-fill" style={{this.meterStyle}}></div>
          </div>
          {{#if this.storedPercent}}
            <div class="sage-ku-panel__confidence-stored">
              {{i18n "sage.stored_confidence" percent=this.storedPercent}}
            </div>
          {{/if}}
        {{/if}}
      </div>

      <ul class="sage-ku-panel__badges">
        {{#if this.freshnessLabel}}
          <li
            class="sage-badge sage-badge--freshness sage-badge--freshness-{{this.freshness}}"
          >
            {{icon "clock"}}
            {{this.freshnessLabel}}
          </li>
        {{/if}}

        {{#if this.tier}}
          <li class="sage-badge sage-badge--tier">
            {{icon "shield-halved"}}
            {{i18n "sage.tier" tier=this.tier}}
          </li>
        {{/if}}

        {{#if this.hasSoScore}}
          <li class="sage-badge sage-badge--so-score">
            {{icon "arrow-up"}}
            {{i18n "sage.so_score" score=this.panel.so_score}}
          </li>
        {{/if}}

        {{#if this.panel.so_accepted}}
          <li class="sage-badge sage-badge--accepted">
            {{icon "check"}}
            {{i18n "sage.so_accepted"}}
          </li>
        {{/if}}

        {{#if this.hasVerifiers}}
          <li class="sage-badge sage-badge--verifiers">
            {{icon "users"}}
            {{i18n "sage.verifiers" count=this.verifiers}}
          </li>
        {{/if}}

        {{#if this.panel.contested}}
          <li class="sage-badge sage-badge--contested">
            {{icon "triangle-exclamation"}}
            {{i18n "sage.contested"}}
          </li>
        {{/if}}
      </ul>

      {{#if this.hasRelated}}
        <div class="sage-ku-panel__related">
          <h4 class="sage-ku-panel__related-title">
            {{i18n "sage.related_title"}}
          </h4>
          <ul class="sage-ku-panel__related-list">
            {{#each this.related as |rel|}}
              <li>
                <a
                  class="sage-ku-panel__related-link"
                  href="/t/{{rel.topic_id}}"
                >{{rel.title}}</a>
              </li>
            {{/each}}
          </ul>
        </div>
      {{/if}}
    </section>
  </template>
}
