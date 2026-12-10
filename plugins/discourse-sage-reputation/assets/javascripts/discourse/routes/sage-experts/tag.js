import Route from "@ember/routing/route";
import { ajax } from "discourse/lib/ajax";

export default class SageExpertsTag extends Route {
  async model(params) {
    const { tag_name } = params;
    const data = await ajax(
      `/sage-rep/leaderboard/${encodeURIComponent(tag_name)}`
    );
    return {
      tagName: tag_name,
      entries: data.leaderboard.map((entry, index) => ({
        ...entry,
        rank: index + 1,
      })),
    };
  }
}
