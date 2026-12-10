import Component from "@glimmer/component";
import { i18n } from "discourse-i18n";

// SAGE "SAP SO Standing" profile section.
//
// Rendered additively on the user profile (user-profile-secondary outlet, which
// lives inside a <dl>) for imported Stack-Overflow-at-SAP users. Binds ONLY to the
// serializer contract `user.sage_profile`:
//
//   { reputation, user_type, badge_count, badges (comma string),
//     top_tags (comma string), answer_count, question_count, up_vote_count }
//
// present only on imported SO users, nil otherwise. Without this section the
// profile shows "new user" with none of the imported expert standing.
export default class SageProfileStanding extends Component {
  // outletArgs.model is the user profile model (see core user/collapsed-info.gjs).
  static shouldRender(args) {
    const model = args.model;
    return !!(model && model.sage_profile);
  }

  get profile() {
    return this.args.outletArgs.model.sage_profile;
  }

  get reputation() {
    return this.profile.reputation;
  }

  get userType() {
    return this.profile.user_type;
  }

  get badgeCount() {
    return this.profile.badge_count;
  }

  // badges / top_tags arrive as comma-joined strings; split to chips, trimming blanks.
  get badges() {
    return this.#splitCsv(this.profile.badges);
  }

  get topTags() {
    return this.#splitCsv(this.profile.top_tags);
  }

  get hasBadges() {
    return this.badges.length > 0;
  }

  get hasTopTags() {
    return this.topTags.length > 0;
  }

  get answerCount() {
    return this.profile.answer_count;
  }

  get questionCount() {
    return this.profile.question_count;
  }

  get upVoteCount() {
    return this.profile.up_vote_count;
  }

  #splitCsv(value) {
    if (!value) {
      return [];
    }
    return String(value)
      .split(",")
      .map((s) => s.trim())
      .filter((s) => s.length > 0);
  }

  <template>
    {{! user-profile-secondary renders inside a <dl>; follow the dt/dd convention. }}
    <div class="sage-profile">
      <dt class="sage-profile__heading">
        {{i18n "sage.profile.heading"}}
      </dt>
      <dd class="sage-profile__body">
        <ul class="sage-profile__stats">
          {{#if this.reputation}}
            <li class="sage-profile__stat sage-profile__stat--reputation">
              <span class="sage-profile__stat-value">{{this.reputation}}</span>
              <span class="sage-profile__stat-label">
                {{i18n "sage.profile.reputation"}}
              </span>
            </li>
          {{/if}}
          {{#if this.answerCount}}
            <li class="sage-profile__stat">
              <span class="sage-profile__stat-value">{{this.answerCount}}</span>
              <span class="sage-profile__stat-label">
                {{i18n "sage.profile.answers"}}
              </span>
            </li>
          {{/if}}
          {{#if this.questionCount}}
            <li class="sage-profile__stat">
              <span
                class="sage-profile__stat-value"
              >{{this.questionCount}}</span>
              <span class="sage-profile__stat-label">
                {{i18n "sage.profile.questions"}}
              </span>
            </li>
          {{/if}}
          {{#if this.upVoteCount}}
            <li class="sage-profile__stat">
              <span class="sage-profile__stat-value">{{this.upVoteCount}}</span>
              <span class="sage-profile__stat-label">
                {{i18n "sage.profile.upvotes"}}
              </span>
            </li>
          {{/if}}
        </ul>

        {{#if this.userType}}
          <p class="sage-profile__user-type">
            {{i18n "sage.profile.user_type" type=this.userType}}
          </p>
        {{/if}}

        {{#if this.hasTopTags}}
          <div class="sage-profile__tags">
            <span class="sage-profile__tags-label">
              {{i18n "sage.profile.expert_in"}}
            </span>
            <span class="sage-profile__tag-chips">
              {{#each this.topTags as |tag|}}
                <span class="sage-profile__tag">{{tag}}</span>
              {{/each}}
            </span>
          </div>
        {{/if}}

        {{#if this.hasBadges}}
          <div class="sage-profile__badges">
            <span class="sage-profile__badges-label">
              {{i18n "sage.profile.badges" count=this.badgeCount}}
            </span>
            <span class="sage-profile__badge-chips">
              {{#each this.badges as |badge|}}
                <span class="sage-profile__badge">{{badge}}</span>
              {{/each}}
            </span>
          </div>
        {{/if}}
      </dd>
    </div>
  </template>
}
