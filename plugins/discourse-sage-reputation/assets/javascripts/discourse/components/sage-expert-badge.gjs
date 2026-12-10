import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import icon from "discourse/ui-kit/helpers/d-icon";
import { i18n } from "discourse-i18n";
import { expertsForTag } from "../lib/experts.js";

// Shown next to a poster's avatar when that user is a subject-matter expert for
// one of the current topic's tags. Resolves the expert set per tag (shared
// cache in lib/experts), so rendering on every post costs one request per tag.
export default class SageExpertBadge extends Component {
  #expertTags = tracked([]);

  constructor() {
    super(...arguments);
    this.#resolve();
  }

  get show() {
    return this.#expertTags.value.length > 0;
  }

  get title() {
    return i18n("sage_reputation.sme.badge_title", {
      tags: this.#expertTags.value.join(", "),
    });
  }

  async #resolve() {
    const post = this.args.outletArgs?.post;
    const tags = this.#tagNames(post?.topic);
    if (!post || tags.length === 0) {
      return;
    }

    const username = post.username;
    const matched = [];
    for (const tagName of tags) {
      const experts = await expertsForTag(tagName);
      if (experts.has(username)) {
        matched.push(tagName);
      }
    }
    this.#expertTags.value = matched;
  }

  // A topic's tags arrive as either plain names or {name} objects depending on
  // the payload; normalize to names so the lookup and the title match.
  #tagNames(topic) {
    return (topic?.tags ?? [])
      .map((t) => (typeof t === "string" ? t : t?.name))
      .filter(Boolean);
  }

  <template>
    {{#if this.show}}
      <span class="sage-expert-badge" title={{this.title}}>
        {{icon "certificate"}}
      </span>
    {{/if}}
  </template>
}
