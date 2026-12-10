import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { settings, themePrefix } from "virtual:theme";
import { ajax } from "discourse/lib/ajax";
import Category from "discourse/models/category";
import dAgeWithTooltip from "discourse/ui-kit/helpers/d-age-with-tooltip";
import { i18n } from "discourse-i18n";
import SageKnowledgeRow from "./sage-knowledge-row.gjs";

export default class SageTrending extends Component {
  #topics = tracked([]);

  constructor() {
    super(...arguments);
    this.#loadTrending();
  }

  get topics() {
    return this.#topics.value;
  }

  async #loadTrending() {
    try {
      const response = await ajax("/top.json", {
        data: { period: "weekly" },
      });
      const list = response.topic_list?.topics ?? [];
      this.#topics.value = list
        .slice(0, settings.trending_limit)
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
    <section class="sage-trending" ...attributes>
      <h3 class="sage-trending__heading">
        {{i18n (themePrefix "sage.trending.heading")}}
      </h3>
      {{#if this.topics.length}}
        <ul class="sage-trending__list">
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
        <p class="sage-trending__empty">
          {{i18n (themePrefix "sage.trending.empty")}}
        </p>
      {{/if}}
    </section>
  </template>
}
