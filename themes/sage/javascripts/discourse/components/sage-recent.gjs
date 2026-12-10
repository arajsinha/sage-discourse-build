import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { settings, themePrefix } from "virtual:theme";
import { ajax } from "discourse/lib/ajax";
import Category from "discourse/models/category";
import dAgeWithTooltip from "discourse/ui-kit/helpers/d-age-with-tooltip";
import { i18n } from "discourse-i18n";
import SageKnowledgeRow from "./sage-knowledge-row.gjs";

export default class SageRecent extends Component {
  #topics = tracked([]);

  constructor() {
    super(...arguments);
    this.#loadRecent();
  }

  get topics() {
    return this.#topics.value;
  }

  async #loadRecent() {
    try {
      const response = await ajax("/latest.json");
      const list = response.topic_list?.topics ?? [];
      this.#topics.value = list
        .slice(0, settings.recent_limit)
        .map((t) => this.#shape(t));
    } catch {
      this.#topics.value = [];
    }
  }

  #shape(topic) {
    return {
      id: topic.id,
      title: topic.title,
      href: `/t/${topic.slug}/${topic.id}`,
      category: Category.findById(topic.category_id),
      meta: topic.last_posted_at ?? topic.bumped_at,
    };
  }

  <template>
    <section class="sage-recent" ...attributes>
      <h3 class="sage-recent__heading">
        {{i18n (themePrefix "sage.recent.heading")}}
      </h3>
      {{#if this.topics.length}}
        <ul class="sage-recent__list">
          {{#each this.topics as |topic|}}
            <SageKnowledgeRow
              @category={{topic.category}}
              @href={{topic.href}}
              @meta={{dAgeWithTooltip topic.meta}}
              @title={{topic.title}}
            />
          {{/each}}
        </ul>
      {{else}}
        <p class="sage-recent__empty">
          {{i18n (themePrefix "sage.recent.empty")}}
        </p>
      {{/if}}
    </section>
  </template>
}
