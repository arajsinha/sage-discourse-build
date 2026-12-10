import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import DUserLink from "discourse/ui-kit/d-user-link";
import icon from "discourse/ui-kit/helpers/d-icon";
import { i18n } from "discourse-i18n";
import { expertsForTag } from "../lib/experts.js";

// "Ask an expert" rail above a topic's replies. Collects the subject-matter
// experts for every tag on the topic, de-duplicated across tags (one person
// expert in two of the topic's tags appears once), so a reader can see who to
// ping. Reuses the shared per-tag cache in lib/experts.
export default class SageAskAnExpert extends Component {
  #experts = tracked([]);

  constructor() {
    super(...arguments);
    this.#resolve();
  }

  get show() {
    return this.#experts.value.length > 0;
  }

  get experts() {
    return this.#experts.value;
  }

  async #resolve() {
    const tags = this.#tagNames(this.args.outletArgs?.model);
    if (tags.length === 0) {
      return;
    }

    const byUsername = new Map();
    for (const tagName of tags) {
      const found = await expertsForTag(tagName);
      found.forEach((expert, username) => {
        if (!byUsername.has(username)) {
          byUsername.set(username, expert);
        }
      });
    }
    this.#experts.value = [...byUsername.values()];
  }

  #tagNames(topic) {
    return (topic?.tags ?? [])
      .map((t) => (typeof t === "string" ? t : t?.name))
      .filter(Boolean);
  }

  <template>
    {{#if this.show}}
      <section class="sage-ask-an-expert">
        <h3 class="sage-ask-an-expert__title">
          {{icon "certificate"}}
          {{i18n "sage_reputation.rail.title"}}
        </h3>
        <ul class="sage-ask-an-expert__list">
          {{#each this.experts as |expert|}}
            <li class="sage-ask-an-expert__item">
              <DUserLink @username={{expert.username}}>
                {{expert.username}}
              </DUserLink>
            </li>
          {{/each}}
        </ul>
      </section>
    {{/if}}
  </template>
}
