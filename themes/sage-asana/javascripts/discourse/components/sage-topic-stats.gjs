import Component from "@glimmer/component";
import { service } from "@ember/service";
import { themePrefix } from "virtual:theme";
import icon from "discourse/helpers/d-icon";
import number from "discourse/helpers/number";
import { i18n } from "discourse-i18n";

// Dark stats strip above the topic footer: views / likes / users, plus a
// Summarize action (discourse-ai topic summary) when available. Mounts in the
// topic-above-footer-buttons outlet. Reads native topic model fields.
export default class SageTopicStats extends Component {
  @service siteSettings;

  get topic() {
    return this.args.outletArgs?.topic;
  }

  get views() {
    return this.topic?.views ?? 0;
  }

  get likes() {
    return this.topic?.like_count ?? 0;
  }

  get users() {
    // distinct participants on the topic
    return (
      this.topic?.participant_count ??
      this.topic?.details?.participants?.length ??
      0
    );
  }

  get summarizeEnabled() {
    return this.siteSettings?.ai_summarization_enabled;
  }

  <template>
    {{#if this.topic}}
      <section class="sage-topic-stats">
        <div class="sage-topic-stats__metrics">
          <div class="sage-topic-stats__metric">
            <span class="sage-topic-stats__value">{{number this.views}}</span>
            <span class="sage-topic-stats__label">{{i18n
                (themePrefix "sage.stats.views")
              }}</span>
          </div>
          <div class="sage-topic-stats__metric">
            <span class="sage-topic-stats__value">{{number this.likes}}</span>
            <span class="sage-topic-stats__label">{{i18n
                (themePrefix "sage.stats.likes")
              }}</span>
          </div>
          <div class="sage-topic-stats__metric">
            <span class="sage-topic-stats__value">{{number this.users}}</span>
            <span class="sage-topic-stats__label">{{i18n
                (themePrefix "sage.stats.users")
              }}</span>
          </div>
        </div>

        {{#if this.summarizeEnabled}}
          <button
            type="button"
            class="sage-topic-stats__summarize btn"
            data-topic-id={{this.topic.id}}
          >
            {{icon "discourse-sparkles"}}
            <span>{{i18n (themePrefix "sage.stats.summarize")}}</span>
          </button>
        {{/if}}
      </section>
    {{/if}}
  </template>
}
