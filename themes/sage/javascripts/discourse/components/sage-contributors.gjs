import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { settings, themePrefix } from "virtual:theme";
import { ajax } from "discourse/lib/ajax";
import dBoundAvatarTemplate from "discourse/ui-kit/helpers/d-bound-avatar-template";
import { i18n } from "discourse-i18n";

/** Top contributors rail: top-N by all-time likes received. */
export default class SageContributors extends Component {
  #items = tracked([]);

  constructor() {
    super(...arguments);
    this.#load();
  }

  get items() {
    return this.#items.value;
  }

  async #load() {
    try {
      const response = await ajax(
        "/directory_items.json?period=all&order=likes_received"
      );
      const limit = settings.contributors_limit ?? 5;
      this.#items.value = (response.directory_items ?? [])
        .slice(0, limit)
        .map((d) => ({
          username: d.user?.username,
          name: d.user?.name,
          avatarTemplate: d.user?.avatar_template,
          metric: d.likes_received ?? 0,
        }));
    } catch {
      this.#items.value = [];
    }
  }

  <template>
    <section class="sage-contributors" ...attributes>
      <h3 class="sage-contributors__heading">
        {{i18n (themePrefix "sage.contributors.heading")}}
      </h3>
      {{#if this.items.length}}
        <ul class="sage-contributors__list">
          {{#each this.items as |item|}}
            <li class="sage-contributor">
              <span class="sage-contributor__avatar">
                {{dBoundAvatarTemplate item.avatarTemplate "medium"}}
              </span>
              <span class="sage-contributor__info">
                <span
                  class="sage-contributor__username"
                >{{item.username}}</span>
                {{#if item.name}}
                  <span class="sage-contributor__name">{{item.name}}</span>
                {{/if}}
              </span>
              <span class="sage-contributor__metric">
                <b class="sage-contributor__metric-value">{{item.metric}}</b>
                <span class="sage-contributor__metric-label">
                  {{i18n (themePrefix "sage.contributors.likes_label")}}
                </span>
              </span>
            </li>
          {{/each}}
        </ul>
      {{else}}
        <p class="sage-contributors__empty">
          {{i18n (themePrefix "sage.contributors.empty")}}
        </p>
      {{/if}}
    </section>
  </template>
}
