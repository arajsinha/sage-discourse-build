import DUserLink from "discourse/ui-kit/d-user-link";
import { i18n } from "discourse-i18n";

export default <template>
  <div class="sage-leaderboard-page">
    <h1 class="sage-leaderboard-page__title">
      {{i18n "sage_reputation.leaderboard.title" tag=@model.tagName}}
    </h1>

    <table class="sage-leaderboard">
      <thead>
        <tr>
          <th class="sage-leaderboard__rank">{{i18n
              "sage_reputation.leaderboard.rank"
            }}</th>
          <th>{{i18n "sage_reputation.leaderboard.user"}}</th>
          <th class="sage-leaderboard__score">{{i18n
              "sage_reputation.leaderboard.score"
            }}</th>
        </tr>
      </thead>
      <tbody>
        {{#each @model.entries as |entry|}}
          <tr class="sage-leaderboard__row">
            <td class="sage-leaderboard__rank">{{entry.rank}}</td>
            <td>
              <DUserLink @username={{entry.username}}>
                {{entry.username}}
              </DUserLink>
            </td>
            <td class="sage-leaderboard__score">{{entry.score}}</td>
          </tr>
        {{/each}}
      </tbody>
    </table>
  </div>
</template>
