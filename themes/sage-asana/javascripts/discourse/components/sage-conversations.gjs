import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { settings, themePrefix } from "virtual:theme";
import { ajax } from "discourse/lib/ajax";
import Category from "discourse/models/category";
import dAgeWithTooltip from "discourse/ui-kit/helpers/d-age-with-tooltip";
import dBoundAvatarTemplate from "discourse/ui-kit/helpers/d-bound-avatar-template";
import dCategoryLink from "discourse/ui-kit/helpers/d-category-link";
import dIcon from "discourse/ui-kit/helpers/d-icon";
import dNumber from "discourse/ui-kit/helpers/d-number";
import dReplaceEmoji from "discourse/ui-kit/helpers/d-replace-emoji";
import { i18n } from "discourse-i18n";
import SageTopContributors from "./sage-top-contributors.gjs";

/**
 * "Community Conversations": the latest 10 topics in a .topic-list table
 * (category pill, simple tags, poster cluster, replies/views/activity), with
 * the monthly top-contributors rail alongside.
 */
export default class SageConversations extends Component {
  #topics = tracked([]);

  constructor() {
    super(...arguments);
    this.#loadLatest();
  }

  get show() {
    return settings.conversations_show;
  }

  get topics() {
    return this.#topics.value;
  }

  async #loadLatest() {
    try {
      const response = await ajax("/latest.json");
      const list = response.topic_list?.topics ?? [];
      const users = this.#indexById(response.users, "id");
      this.#topics.value = list.slice(0, 10).map((t) => this.#shape(t, users));
    } catch {
      this.#topics.value = [];
    }
  }

  #indexById(arr, key = "id") {
    return new Map((arr ?? []).map((x) => [x[key], x]));
  }

  #shape(topic, users) {
    const posters = (topic.posters ?? [])
      .map((p) => users.get(p.user_id))
      .filter(Boolean)
      .slice(0, 5)
      .map((u) => ({
        username: u.username,
        avatarTemplate: u.avatar_template,
      }));
    return {
      id: topic.id,
      slug: topic.slug,
      title: topic.title,
      category: Category.findById(topic.category_id),
      replies: Math.max(0, (topic.posts_count ?? 1) - 1),
      views: topic.views ?? 0,
      hot: (topic.views ?? 0) >= 1000,
      activity: topic.last_posted_at ?? topic.bumped_at,
      tags: (topic.tags ?? []).map((t) =>
        typeof t === "string"
          ? { name: t, slug: t }
          : { name: t.name, slug: t.slug }
      ),
      posters,
    };
  }

  <template>
    {{#if this.show}}
      <section class="section homepage-content__community">
        <div class="custom-topic-list">
          <h2 class="section-heading">
            {{i18n (themePrefix "sage.sections.conversations")}}
          </h2>
          <ul class="nav-pills">
            <li><a class="active" href="/latest">
                {{i18n (themePrefix "sage.sections.latest")}}
              </a></li>
          </ul>

          <table class="topic-list">
            <thead>
              <tr>
                <th class="default">
                  <span>{{dIcon "list"}}
                    {{i18n (themePrefix "sage.table.topic")}}</span>
                </th>
                <th class="posters"></th>
                <th>{{i18n (themePrefix "sage.table.replies")}}</th>
                <th>{{i18n (themePrefix "sage.table.views")}}</th>
                <th class="activity">{{i18n
                    (themePrefix "sage.table.activity")
                  }}</th>
              </tr>
            </thead>
            <tbody>
              {{#each this.topics as |topic|}}
                <tr class="topic-list-item">
                  <td class="main-link">
                    <span class="link-top-line">
                      <a
                        class="title"
                        href="/t/{{topic.slug}}/{{topic.id}}"
                      >{{dReplaceEmoji topic.title}}</a>
                    </span>
                    <div class="link-bottom-line">
                      {{#if topic.category}}
                        {{dCategoryLink topic.category hideParent=true}}
                      {{/if}}
                      {{#each topic.tags as |tag|}}
                        <a
                          class="discourse-tag simple"
                          href="/tag/{{tag.slug}}"
                        >{{tag.name}}</a>
                      {{/each}}
                    </div>
                  </td>
                  <td class="posters">
                    <div class="posters-grid">
                      {{#each topic.posters as |poster|}}
                        {{dBoundAvatarTemplate
                          poster.avatarTemplate
                          "small"
                          title=poster.username
                        }}
                      {{/each}}
                    </div>
                  </td>
                  <td class="num"><span class="number">{{dNumber
                        topic.replies
                      }}</span></td>
                  <td class="num"><span
                      class="number {{if topic.hot 'hot'}}"
                    >{{dNumber topic.views}}</span></td>
                  <td class="activity num">{{dAgeWithTooltip
                      topic.activity
                    }}</td>
                </tr>
              {{/each}}
            </tbody>
          </table>

          <a class="btn btn-default see-all" href="/latest">
            {{i18n (themePrefix "sage.actions.see_all")}}
          </a>
        </div>

        <SageTopContributors />
      </section>
    {{/if}}
  </template>
}
