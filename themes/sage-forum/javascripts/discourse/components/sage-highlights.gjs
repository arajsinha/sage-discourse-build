import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { settings } from "virtual:theme";
import { ajax } from "discourse/lib/ajax";
import Category from "discourse/models/category";
import dAgeWithTooltip from "discourse/ui-kit/helpers/d-age-with-tooltip";
import dCategoryLink from "discourse/ui-kit/helpers/d-category-link";
import dReplaceEmoji from "discourse/ui-kit/helpers/d-replace-emoji";

/**
 * Featured band: two curated panels (.custom-category-columns) on a grey band.
 * Each panel lists the latest topics of the category picked in its setting.
 */
export default class SageHighlights extends Component {
  #left = tracked([]);
  #right = tracked([]);

  constructor() {
    super(...arguments);
    this.#load();
  }

  get left() {
    return this.#left.value;
  }

  get right() {
    return this.#right.value;
  }

  async #fetch(categorySetting) {
    const categoryId = parseInt(categorySetting?.split("|")[0], 10);
    const source = categoryId
      ? `/c/${categoryId}/l/latest.json`
      : "/latest.json";
    try {
      const response = await ajax(source);
      return (response.topic_list?.topics ?? []).slice(0, 3).map((t) => ({
        id: t.id,
        slug: t.slug,
        title: t.title,
        category: Category.findById(t.category_id),
        age: t.last_posted_at ?? t.bumped_at,
      }));
    } catch {
      return [];
    }
  }

  async #load() {
    this.#left.value = await this.#fetch(settings.highlights_left_category);
    this.#right.value = await this.#fetch(settings.highlights_right_category);
  }

  <template>
    <section class="homepage-content__featured">
      <div class="custom-category-columns">
        <div class="custom-category-column">
          <h2>{{settings.highlights_left_title}}</h2>
          {{#each this.left as |topic|}}
            <div class="row">
              <div class="main">
                <a
                  class="t"
                  href="/t/{{topic.slug}}/{{topic.id}}"
                >{{dReplaceEmoji topic.title}}</a>
                {{#if topic.category}}
                  {{dCategoryLink topic.category hideParent=true}}
                {{/if}}
              </div>
              <div class="age">{{dAgeWithTooltip topic.age}}</div>
            </div>
          {{/each}}
        </div>
        <div class="custom-category-column">
          <h2>{{settings.highlights_right_title}}</h2>
          {{#each this.right as |topic|}}
            <div class="row">
              <div class="main">
                <a
                  class="t"
                  href="/t/{{topic.slug}}/{{topic.id}}"
                >{{dReplaceEmoji topic.title}}</a>
                {{#if topic.category}}
                  {{dCategoryLink topic.category hideParent=true}}
                {{/if}}
              </div>
              <div class="age">{{dAgeWithTooltip topic.age}}</div>
            </div>
          {{/each}}
        </div>
      </div>
    </section>
  </template>
}
