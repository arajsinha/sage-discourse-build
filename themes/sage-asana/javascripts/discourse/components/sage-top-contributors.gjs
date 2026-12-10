import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { themePrefix } from "virtual:theme";
import { ajax } from "discourse/lib/ajax";
import dBoundAvatarTemplate from "discourse/ui-kit/helpers/d-bound-avatar-template";
import dIcon from "discourse/ui-kit/helpers/d-icon";
import { i18n } from "discourse-i18n";

/**
 * Monthly top-contributors rail: top 5 by post count from
 * /directory_items.json. Each row has an avatar with a star flair, username,
 * name/title and a right-aligned post count.
 */
export default class SageTopContributors extends Component {
  #items = tracked([]);

  constructor() {
    super(...arguments);
    this.#loadContributors();
  }

  get items() {
    return this.#items.value;
  }

  async #loadContributors() {
    try {
      const response = await ajax(
        "/directory_items.json?period=monthly&order=post_count"
      );
      this.#items.value = (response.directory_items ?? [])
        .slice(0, 5)
        .map((d) => ({
          username: d.user?.username,
          name: d.user?.name,
          avatarTemplate: d.user?.avatar_template,
          posts: d.post_count ?? 0,
        }));
    } catch {
      this.#items.value = [];
    }
  }

  <template>
    <aside class="homepage-content__rail">
      <div class="top-contributors">
        <h3>{{i18n (themePrefix "sage.sections.top_contributors")}}</h3>
        {{#each this.items as |item|}}
          <div class="top-contributors__user">
            <span class="uimg">
              {{dBoundAvatarTemplate item.avatarTemplate "large"}}
              <span class="flair">{{dIcon "star"}}</span>
            </span>
            <span class="top-contributors__meta">
              <div class="top-contributors__username">{{item.username}}</div>
              <div class="top-contributors__name">{{item.name}}</div>
            </span>
            <span class="top-contributors__posts">
              <b>{{item.posts}}</b>
              <span>{{i18n
                  (themePrefix "sage.contributors.posts_label")
                }}</span>
            </span>
          </div>
        {{/each}}
        <div class="top-contributors__view-all">
          <a class="btn btn-default" href="/u?period=monthly&order=post_count">
            {{i18n (themePrefix "sage.actions.see_more")}}
            {{dIcon "plus"}}
          </a>
        </div>
      </div>
    </aside>
  </template>
}
