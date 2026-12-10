import { concat, get } from "@ember/helper";
import { htmlSafe } from "@ember/template";
import { i18n } from "discourse-i18n";

// SAGE analytics: agent-vs-human acceptance over the window. Reads the route model
// (the /sage/analytics payload) and shows retrieval/accepted/applied/rejected for
// each actor class as a small table with proportional bars.
//
// Payload contract:
//   { window_days, agent:{retrieval,accepted,applied,rejected},
//     human:{...}, totals:{...} }

const METRICS = ["retrieval", "accepted", "applied", "rejected"];

// Largest single value across both actor buckets — used to scale the bars.
function maxValue(model) {
  let max = 0;
  for (const actor of ["agent", "human"]) {
    const bucket = model[actor] || {};
    for (const m of METRICS) {
      const v = bucket[m] || 0;
      if (v > max) {
        max = v;
      }
    }
  }
  return max || 1;
}

function barStyle(value, model) {
  const pct = Math.round(((value || 0) / maxValue(model)) * 100);
  return htmlSafe(`width: ${Math.max(0, Math.min(100, pct))}%`);
}

<template>
  <div class="sage-analytics admin-container">
    <h2 class="sage-analytics__title">{{i18n "sage.analytics.title"}}</h2>
    <p class="sage-analytics__window">
      {{i18n "sage.analytics.window" days=@model.window_days}}
    </p>

    {{#if @model._error}}
      <div class="sage-analytics__error alert alert-error">
        {{i18n "sage.analytics.error"}}
      </div>
    {{/if}}

    <table class="sage-analytics__table">
      <thead>
        <tr>
          <th>{{i18n "sage.analytics.metric"}}</th>
          <th>{{i18n "sage.analytics.agent"}}</th>
          <th>{{i18n "sage.analytics.human"}}</th>
        </tr>
      </thead>
      <tbody>
        {{#each METRICS as |metric|}}
          <tr class="sage-analytics__row sage-analytics__row--{{metric}}">
            <td class="sage-analytics__metric-name">
              {{i18n (concat "sage.analytics.metrics." metric)}}
            </td>
            <td class="sage-analytics__cell sage-analytics__cell--agent">
              <span class="sage-analytics__count">
                {{get @model.agent metric}}
              </span>
              <span class="sage-analytics__bar" aria-hidden="true">
                <span
                  class="sage-analytics__bar-fill sage-analytics__bar-fill--agent"
                  style={{barStyle (get @model.agent metric) @model}}
                ></span>
              </span>
            </td>
            <td class="sage-analytics__cell sage-analytics__cell--human">
              <span class="sage-analytics__count">
                {{get @model.human metric}}
              </span>
              <span class="sage-analytics__bar" aria-hidden="true">
                <span
                  class="sage-analytics__bar-fill sage-analytics__bar-fill--human"
                  style={{barStyle (get @model.human metric) @model}}
                ></span>
              </span>
            </td>
          </tr>
        {{/each}}
      </tbody>
    </table>

    {{#if @model.totals}}
      <p class="sage-analytics__totals">
        {{i18n
          "sage.analytics.totals"
          agent=@model.totals.agent
          human=@model.totals.human
        }}
      </p>
    {{/if}}
  </div>
</template>
