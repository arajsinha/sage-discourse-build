import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { fn } from "@ember/helper";
import { on } from "@ember/modifier";
import { action } from "@ember/object";
import { service } from "@ember/service";
import { settings, themePrefix } from "virtual:theme";
import { i18n } from "discourse-i18n";

export default class SageSearch extends Component {
  @service router;

  #query = tracked("");

  get query() {
    return this.#query.value;
  }

  get chips() {
    return settings.search_chips ?? [];
  }

  @action
  updateQuery(event) {
    this.#query.value = event.target.value;
  }

  @action
  submit(event) {
    event.preventDefault();
    const q = this.#query.value.trim();
    if (!q) {
      return;
    }
    this.router.transitionTo("full-page-search", { queryParams: { q } });
  }

  @action
  submitChip(chip) {
    this.router.transitionTo("full-page-search", {
      queryParams: { q: chip },
    });
  }

  <template>
    <div class="sage-search">
      <form class="sage-search__form" {{on "submit" this.submit}}>
        <input
          aria-label={{i18n (themePrefix "sage.hero.search_aria_label")}}
          class="sage-search__input"
          placeholder={{i18n (themePrefix "sage.hero.search_placeholder")}}
          type="search"
          value={{this.query}}
          {{on "input" this.updateQuery}}
        />
        <button class="sage-search__submit" type="submit">{{i18n
            (themePrefix "sage.hero.search_submit")
          }}</button>
      </form>
      {{#if this.chips}}
        <div class="sage-search__chips">
          {{#each this.chips as |chip|}}
            <button
              class="sage-search__chip"
              type="button"
              {{on "click" (fn this.submitChip chip)}}
            >{{chip}}</button>
          {{/each}}
        </div>
      {{/if}}
    </div>
  </template>
}
