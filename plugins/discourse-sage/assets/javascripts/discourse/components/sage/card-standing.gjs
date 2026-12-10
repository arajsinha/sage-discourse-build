import Component from "@glimmer/component";
import icon from "discourse/ui-kit/helpers/d-icon";
import { i18n } from "discourse-i18n";

// Compact SAGE standing chip for the user hover-card (user-card-metadata outlet).
// Binds to the same `user.sage_profile` contract the backend exposes on the
// user_card serializer. Shows just reputation at a glance; the full breakdown
// lives on the profile page (profile-standing.gjs).
export default class SageCardStanding extends Component {
  // user-card-metadata passes the user as outletArgs.user.
  static shouldRender(args) {
    return !!(args.user && args.user.sage_profile);
  }

  get reputation() {
    return this.args.outletArgs.user.sage_profile.reputation;
  }

  <template>
    {{#if this.reputation}}
      <div class="user-card-metadata-outlet sage-card-standing" ...attributes>
        <span class="desc">
          {{icon "star"}}
          {{i18n "sage.profile.reputation"}}
        </span>
        <span class="sage-card-standing__value">{{this.reputation}}</span>
      </div>
    {{/if}}
  </template>
}
