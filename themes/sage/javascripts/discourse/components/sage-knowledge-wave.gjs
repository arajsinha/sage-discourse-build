import Component from "@glimmer/component";
import { trustHTML } from "@ember/template";

// Animated knowledge-wave SVG art for the SAGE hero. Adapted and simplified
// from the SAGE app's KnowledgeWave (HomePage.tsx lines 228–412): 6 brand
// lines vs the source's 7, and path/opacity values adjusted for the theme
// viewport. Pure SVG/CSS, no external assets. Decorative only — aria-hidden="true".
//
// The travelling-light effect works through two mechanisms:
//   1. Per-line linearGradient elements carry class .kw-flowgrad, which the
//      CSS @keyframes kw-flowgrad slides across the viewBox (translateX 220 px
//      per period). spreadMethod="repeat" tiles the gradient seamlessly.
//   2. .kw-node elements pulse via kw-pulse; .kw-link lines shimmer via
//      kw-shimmer. All motion is suppressed by the prefers-reduced-motion
//      block in _sage-hero.scss.

const BRAND_LINES = [
  {
    id: "b0",
    d: "M40 332C150 300 250 236 340 196 420 160 470 150 520 150",
    w: 1.5,
    o: 0.55,
    delay: "-3.1s",
    dur: "6.5s",
  },
  {
    id: "b1",
    d: "M44 312C154 282 254 216 344 176 424 142 474 132 520 132",
    w: 1.5,
    o: 0.5,
    delay: "-0.7s",
    dur: "7.8s",
  },
  {
    id: "b2",
    d: "M50 292C160 262 258 196 348 156 428 122 478 112 520 114",
    w: 1.4,
    o: 0.45,
    delay: "-5.4s",
    dur: "5.9s",
  },
  {
    id: "b3",
    d: "M58 272C166 242 262 176 352 136 432 104 482 94 520 96",
    w: 1.4,
    o: 0.4,
    delay: "-1.9s",
    dur: "7.1s",
  },
  {
    id: "b4",
    d: "M66 254C172 224 268 156 358 118 436 86 486 76 520 78",
    w: 1.2,
    o: 0.32,
    delay: "-4.3s",
    dur: "8.4s",
  },
  {
    id: "b5",
    d: "M50 316C162 286 260 220 350 180 430 146 480 136 520 138",
    w: 1.2,
    o: 0.28,
    delay: "-6.8s",
    dur: "6.7s",
  },
];

// Info echo: staggered delay = -(2.5 + 0.7 * i)
const INFO_LINES = [
  {
    id: "i0",
    d: "M36 338C150 312 246 252 338 210 418 174 470 166 520 166",
    w: 1.1,
    o: 0.3,
    delay: "-2.5s",
  },
  {
    id: "i1",
    d: "M54 300C164 272 258 208 346 168 426 134 478 124 520 126",
    w: 1,
    o: 0.22,
    delay: "-3.2s",
  },
  {
    id: "i2",
    d: "M74 258C182 230 272 166 360 128 438 98 488 88 520 90",
    w: 1,
    o: 0.16,
    delay: "-3.9s",
  },
];

// Pre-compute safe style strings for each gradient so we avoid string
// concatenation inside the template (which would trigger the lint rule).
const BRAND_STYLES = BRAND_LINES.map((ln) =>
  trustHTML(`animation-delay:${ln.delay};animation-duration:${ln.dur}`)
);
const INFO_STYLES = INFO_LINES.map((ln) =>
  trustHTML(`animation-delay:${ln.delay}`)
);

export default class SageKnowledgeWave extends Component {
  get brandLines() {
    return BRAND_LINES.map((ln, i) => ({ ...ln, style: BRAND_STYLES[i] }));
  }

  get infoLines() {
    return INFO_LINES.map((ln, i) => ({ ...ln, style: INFO_STYLES[i] }));
  }

  <template>
    <div class="sage-knowledge-wave">
      <svg
        aria-hidden="true"
        fill="none"
        preserveAspectRatio="xMaxYMid slice"
        viewBox="0 0 520 340"
      >
        <defs>
          <radialGradient cx="88%" cy="78%" id="kw-fade" r="85%">
            <stop offset="0%" stop-color="white" stop-opacity="1" />
            <stop offset="55%" stop-color="white" stop-opacity="0.85" />
            <stop offset="100%" stop-color="white" stop-opacity="0" />
          </radialGradient>
          <mask id="kw-mask">
            <rect fill="url(#kw-fade)" height="340" width="520" x="0" y="0" />
          </mask>

          {{#each this.brandLines as |ln|}}
            <linearGradient
              class="kw-flowgrad"
              gradientUnits="userSpaceOnUse"
              id="kw-flow-{{ln.id}}"
              spreadMethod="repeat"
              style={{ln.style}}
              x1="-220"
              x2="0"
              y1="0"
              y2="0"
            >
              <stop
                offset="0%"
                stop-color="var(--sage-brand)"
                stop-opacity="0.3"
              />
              <stop
                offset="42%"
                stop-color="var(--sage-brand)"
                stop-opacity="0.5"
              />
              <stop
                offset="50%"
                stop-color="var(--kw-highlight)"
                stop-opacity="1"
              />
              <stop
                offset="58%"
                stop-color="var(--sage-brand)"
                stop-opacity="0.5"
              />
              <stop
                offset="100%"
                stop-color="var(--sage-brand)"
                stop-opacity="0.3"
              />
            </linearGradient>
          {{/each}}

          {{#each this.infoLines as |ln|}}
            <linearGradient
              class="kw-flowgrad kw-flowgrad-slow"
              gradientUnits="userSpaceOnUse"
              id="kw-flow-{{ln.id}}"
              spreadMethod="repeat"
              style={{ln.style}}
              x1="-220"
              x2="0"
              y1="0"
              y2="0"
            >
              <stop
                offset="0%"
                stop-color="var(--sage-info)"
                stop-opacity="0.2"
              />
              <stop
                offset="42%"
                stop-color="var(--sage-info)"
                stop-opacity="0.34"
              />
              <stop
                offset="50%"
                stop-color="var(--sage-info)"
                stop-opacity="1"
              />
              <stop
                offset="58%"
                stop-color="var(--sage-info)"
                stop-opacity="0.34"
              />
              <stop
                offset="100%"
                stop-color="var(--sage-info)"
                stop-opacity="0.2"
              />
            </linearGradient>
          {{/each}}
        </defs>

        <g mask="url(#kw-mask)">
          <g fill="none" stroke-linecap="round">
            {{#each this.brandLines as |ln|}}
              <path
                class="kw-line"
                d={{ln.d}}
                opacity={{ln.o}}
                stroke="url(#kw-flow-{{ln.id}})"
                stroke-width={{ln.w}}
              />
            {{/each}}
          </g>
          <g fill="none" stroke-linecap="round">
            {{#each this.infoLines as |ln|}}
              <path
                class="kw-line"
                d={{ln.d}}
                opacity={{ln.o}}
                stroke="url(#kw-flow-{{ln.id}})"
                stroke-width={{ln.w}}
              />
            {{/each}}
          </g>
          <g opacity="0.6">
            <line
              class="kw-link"
              opacity="0.35"
              stroke="var(--sage-brand)"
              stroke-width="0.9"
              x1="300"
              x2="360"
              y1="214"
              y2="150"
            />
            <line
              class="kw-link"
              opacity="0.3"
              stroke="var(--sage-brand)"
              stroke-width="0.9"
              x1="360"
              x2="430"
              y1="150"
              y2="120"
            />
            <circle
              class="kw-node"
              cx="300"
              cy="214"
              fill="var(--sage-brand)"
              r="3"
            />
            <circle
              class="kw-node"
              cx="360"
              cy="150"
              fill="var(--sage-brand)"
              r="3.5"
            />
            <circle
              class="kw-node"
              cx="430"
              cy="120"
              fill="var(--sage-info)"
              r="2.5"
            />
            <circle
              class="kw-node"
              cx="398"
              cy="182"
              fill="var(--sage-brand)"
              opacity="0.6"
              r="2"
            />
          </g>
        </g>
      </svg>
    </div>
  </template>
}
