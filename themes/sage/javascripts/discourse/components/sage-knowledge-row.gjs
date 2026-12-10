import dCategoryLink from "discourse/ui-kit/helpers/d-category-link";

/**
 * Shared presentational row for a single knowledge topic. Rendered by both
 * SageTrending and SageRecent — no data fetching, no side effects.
 */
const SageKnowledgeRow = <template>
  <li class="sage-knowledge-row" ...attributes>
    <a class="sage-knowledge-row__title" href={{@href}}>{{@title}}</a>
    {{#if @category}}
      <span class="sage-knowledge-row__category">
        {{dCategoryLink @category hideParent=true}}
      </span>
    {{/if}}
    {{#if @meta}}
      <span class="sage-knowledge-row__meta">{{@meta}}</span>
    {{/if}}
  </li>
</template>;

export default SageKnowledgeRow;
