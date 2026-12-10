import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { settings } from "virtual:theme";
import { ajax } from "discourse/lib/ajax";
import dNumber from "discourse/ui-kit/helpers/d-number";

/** Maps a stat_tile source key to the matching field on about.stats. */
const SOURCE_MAP = {
  topics: "topic_count",
  posts: "post_count",
  users: "user_count",
  likes: "like_count",
};

export default class SageStatStrip extends Component {
  #tiles = tracked([]);

  constructor() {
    super(...arguments);
    this.#load();
  }

  get tiles() {
    return this.#tiles.value;
  }

  async #load() {
    try {
      const response = await ajax("/about.json");
      const stats = response?.about?.stats ?? {};
      this.#tiles.value = (settings.stat_tiles ?? []).map((tile) => ({
        key: tile.key,
        label: tile.label,
        value: stats[SOURCE_MAP[tile.source]] ?? 0,
      }));
    } catch {
      this.#tiles.value = [];
    }
  }

  <template>
    <div class="sage-stat-strip">
      {{#each this.tiles as |tile|}}
        <div class="sage-stat-tile" data-key={{tile.key}}>
          <span class="sage-stat-tile__value">{{dNumber tile.value}}</span>
          <span class="sage-stat-tile__label">{{tile.label}}</span>
        </div>
      {{/each}}
    </div>
  </template>
}
