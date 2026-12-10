# SAGE Forum Design Sheet (inspired by forum.asana.com)

3 Dec 2026 · @Abhi

## Ground rules

We rebuild forum.asana.com's design language on SAGE: its layout, components, spacing, type scale and motion. We do not copy Asana's brand assets. All values below were measured from the live site on 3 Dec 2026 with Playwright, at 1440 × 900 and 390 × 844 (mobile). The site runs Discourse with a custom theme ("Discourse Asana Theme") plus about 20 theme components.

| Take (design language) | Leave out (Asana's brand) |
| --- | --- |
| Two-row header, left sidebar, 1280 px content column | The Asana logo, wordmark and favicon |
| Black-and-white neutral system with one accent colour | Asana's coral/purple brand colours as the identity |
| Pill buttons, bordered category pills, filled tag pills | The "Asana Lausanne" / "TWK Lausanne" fonts (licensed to Asana) |
| Dark hero with a dot grid, gradient headline, stats row, search pill | Their hero network illustration, Yeti, unicorn and spotlight imagery |
| Card grid with a hover lift, dark spotlight and pre-footer sections | Their copy, product names, badge names and icons |
| Topic page, profile and badge-card layouts | The marketing nav bar from asana.com (it is a separate site embedded on top) |

The palette and font in this sheet are SAGE defaults that need your confirmation (see Open questions). Everything is expressed as tokens, so changing the brand later is a one-file edit.

## Colour tokens

The look is near-black on white, with one accent colour used sparingly (links, active states, the timeline dot) and a warm gradient used only in the hero headline. These go into a Discourse colour scheme, plus custom properties in the theme.

Discourse colour scheme (Admin → Appearance → Colours, or color_schemes in the theme's about.json)

| Discourse variable | Measured on Asana | SAGE default | Used for |
| --- | --- | --- | --- |
| primary | #0D0D0D (scheme says #111111, theme overrides) | #0D0D0D | Text, primary buttons, dark sections |
| secondary | #FFFFFF | #FFFFFF | Page background, text on dark |
| tertiary | #6A0085 (purple) | #0070F2 (to confirm) | Links, active tab underline, timeline dot, focus |
| quaternary | #0D0D0D | #0D0D0D | Nav highlights |
| header_background | #FFFFFF | #FFFFFF | Header bar |
| header_primary | #1B2432 | #1B2432 | Header text and icons |
| highlight | #FFFFFF (bg #333333) | same | Search highlights |
| danger | #E8384F | #E8384F | Errors, destructive buttons |
| success | #37C5AB | #37C5AB | Solved, success states |
| love | #FC636B | #FC636B | Like heart |
| selected (--d-selected) | #D1F0FF | #D1F0FF | Active sidebar item background |
| hover (--d-hover) | #F2F2F2 | #F2F2F2 | Generic hover background |

Neutral scale (the theme overrides Discourse's computed greys with fixed values; copy this exactly)

| Token | Value | Typical use |
| --- | --- | --- |
| --primary-50 | #FAFAFA | Sidebar link hover |
| --primary-100 | #F3F3F3 | Topic row hover, nav pill background |
| --primary-200 | #E7E7E7 | Card borders, dividers |
| --primary-300 | #C8C8C8 | Staff pill border |
| --primary-400 | #B0B0B0 | Card border on hover |
| --primary-500 | #979797 | Disabled text |
| --primary-600 | #808080 | Table headers (measured #888) |
| --primary-700 | #6E6E6E | Muted text, tag text |
| --primary-800 | #505050 | Sidebar link text |
| --primary-900 | #3D3D3D | Sidebar link hover text |

Theme custom properties (:root in the theme's common/common.scss)

| Token | Asana value | SAGE default | Notes |
| --- | --- | --- | --- |
| --sage-hero-bg | #0D0D0D + dot grid | #0D0D0D + dot grid | Dots: radial-gradient(color-mix(in srgb, #fff 22%, transparent) 0.7px, transparent 0.7px), background-size: 22px 22px |
| --sage-gradient-text | linear-gradient(100deg, #FF706C, #FFBACA 50%, #DEC4FF) | linear-gradient(100deg, #4DB1FF, #A0C8FF 50%, #C9B8FF) (to confirm) | Hero headline accent words only |
| --sage-accent-soft | #FFEAEC (nav pill active bg) | #E5F1FF | Active nav pill background |
| --sage-accent-ink | #690031 (nav pill active text) | #003F8A | Active nav pill text |
| --sage-tag-fill | #FFDCFF (pink tag pills) | #E9E4FF | Filled "product" tag pills |
| --sage-pill-ambassador-bg | #FF584A | #FF584A or accent | Filled role pill (e.g. "Ambassador") |
| --sage-pill-staff-bg / border | #FFFFFF / #C8C8C8 | same | Outlined role pill (e.g. "Staff") |
| --sage-prefooter-bg | #0D0D0D | #0D0D0D | "Still have questions?" band and footer |

Category colours are set per category in Discourse (Asana uses about 30, e.g. #FCBD01, #62D26F, #7A6FF0, #FF5263, #4573D2). They show only as small square icons and in category headers, never as large fills.

## Typography

One neo-grotesque sans for everything, mostly at weight 400, with large light headings and generous line height. Asana uses its licensed "Asana Lausanne" (300, 400, 500, 600–900). SAGE default: SAP's "72" font if you can bundle it, otherwise Inter (open licence), which has a very similar feel. Set it once as --font-family and --heading-font-family.

| Element | Selector (Discourse) | Size / line height | Weight | Other |
| --- | --- | --- | --- | --- |
| Body text | body | 16 px / 28 px | 400 | Colour #0D0D0D |
| Post body | .cooked, .cooked p | 16 px / 25.6 px | 400 | Colour #585858; padding 24px 12px 4px |
| Hero headline | homepage h1 | 43.2 px / 47.5 px (≈ 2.7rem / 1.1) | 400 | White; second line uses the gradient text |
| Section heading | homepage h2 ("Explore by…") | 28 px / 35 px | 400 | |
| Card title | card h3 | 17 px / 23 px | 400 | |
| Topic page title | .fancy-title | 32 px / 38.6 px | 300 (light) | |
| Topic list title | .topic-list .main-link a.title | 15 px / 18 px | 400 | |
| Search result title | .topic-title | 18.4 px / 22 px | 400 | |
| Table header | .topic-list th | 16 px / 19.2 px | 400 | Uppercase, letter-spacing 1px, #888 |
| Sidebar link | .sidebar-section-link | 16 px | 400 | #505050 |
| Sidebar section header | .sidebar-section-header | 12.1 px | 600 | Uppercase, letter-spacing 0.6px |
| Category pill | .badge-category__wrapper (in lists) | ≈ 11.5 px | 500 | Uppercase, letter-spacing ≈ 0.5px |
| Tag | .discourse-tag | 12.1 px / 17 px | 400 | #6E6E6E |
| Stat number | hero stats | ≈ 28 px | 400 | White |
| Stat label | hero stats | ≈ 13 px | 400 | White |
| Search input | hero search | 16–18 px | 300 | Letter-spacing 0.4px |
| Buttons | .btn | 14–16 px | 400 | Header buttons 13.9 px |
| Username in post | .names .username | ≈ 20 px | 400 | User title next to it in #888, same size |

Rules: no bold body text except table numbers and names; headings stay at 400 or 300; uppercase only for tiny labels (section headers, category pills, table heads).

## Layout and spacing

The frame is a white header, a fixed left sidebar, and a content column that is mostly white with full-bleed dark bands.

| Part | Value |
| --- | --- |
| Header (.d-header) | 56–58 px tall (--header-height: 3.5rem), white, shadow 0 2px 12px 0 rgba(36,50,66,0.075), horizontal padding 57.6px. Left: sidebar toggle (three-bar icon, 61×45) + site title "Community" in 22px. Right: "Sign Up" (black pill), "Log in" (black pill with person icon), search icon (46×46, 50% radius) |
| Optional top bar | Asana embeds its marketing nav (68 px) above the header. For SAGE: replace with an optional thin SAP/SAGE bar via a theme component, or omit |
| Sidebar (.sidebar-wrapper) | 272 px wide, white, right border 1px #E7E7E7. Links 35 px tall, 4px radius, 16px text, icon 16 px at left. Sections separated by 1px dividers with an uppercase 12px header and a chevron |
| Sidebar active item | Background #D1F0FF, text #0D0D0D |
| Content column | --asana-homepage-width: 1280px (→ --sage-content-width); desktop side padding up to 124 px; --d-main-content-gap: 0 |
| Hero padding | 48px clamp(32px, 4vw, 64px), gap 40px between text and illustration |
| Section rhythm | About 64–80 px between homepage sections; 20–24 px gutters between cards |
| Radii | --border-radius: 3px (inputs), --border-radius-lg: 6px (cards), --border-radius-xl: 16px (big panels, pre-footer cards), --button-border-radius: 50px (all buttons and search) |
| Shadows | Default --box-shadow: 0 0 4px 0 rgba(0,0,0,0.15); card hover 0 5px 10px 0 rgba(0,0,0,0.12–0.15); header as above. No other shadows |
| Borders | 1px solid #E7E7E7 everywhere (cards, rows, dividers) |
| Breakpoint | Mobile view (Discourse mobile-view) below ≈ 768 px: sidebar becomes a drawer from the hamburger; cards stack in one column with 24 px side margins; hero stats sit in three columns with centred labels |

The topic list sits in the content column at about 700 px when a right-hand panel is shown (homepage), and full width on /latest.

## Components

Every interactive element is a pill (50px radius), and every container is a thin-bordered white card. Each component below says what to style and how.

| Component | Spec |
| --- | --- |
| Primary button (.btn-primary) | Background #0D0D0D, white text, 50px radius, 1px transparent border, padding ≈ 7px 14px in header, 12px 24px in content. Hover: background #6E6E6E. Set --d-button-primary-bg-color: var(--primary) |
| Outline button (.btn-default on light) | Transparent, 1px #0D0D0D border, black text, 50px radius, padding 12px 24px (e.g. "See all", "See more +") |
| Outline button on dark | Transparent, 1px white border, white text. Hover: background #E7E7E7, text #0D0D0D, border #6E6E6E |
| White button on dark | White background, black text, 50px radius, 12px 24px ("Ask a question") |
| Icon button | 45–46 px circle, transparent, 3.4px padding (header search, sidebar toggle) |
| Arrow button | 32 px black circle with white → icon; sits at the right of pre-footer cards |
| Button motion | --d-button-transition: none — colour changes are instant |
| Hero search | White pill, 56 px tall, ≈ 600 px wide, padding 18px 28px 18px 72px, magnifier icon at 28 px from the left, placeholder "Search" in #888, weight 300 |
| Nav pills (Latest / Categories) | Background #F3F3F3, 16px/24px weight 500, padding 16px 32px, fully rounded. Active: background --sage-accent-soft, text --sage-accent-ink |
| Breadcrumb dropdowns ("categories >", "Tags >") | Grey #E7E7E7 blocks, 4px radius, 48 px tall, chevron right |
| Topic list header | Columns: TOPIC (uppercase, list icon) · Replies · Views · Activity, #888, letter-spacing 1px |
| Topic list row | 1px bottom border #E7E7E7, transparent background; hover background #F3F3F3 with pointer cursor. Title 15–16 px; under it a category pill, tags and vote count. Right side: up to 5 poster avatars (24 px circles) in a cluster, then replies, views, activity in #888 |
| Category pill (in lists and topic header) | 1px #C8C8C8 border, white, fully rounded, uppercase ≈ 11.5px, padding 2px 8px. No coloured square |
| Tag pill (filled) | Background --sage-tag-fill, black text 12px weight 500, fully rounded, padding 2px 12px — used for the "product" tag group |
| Plain tag | Underlined grey link text, comma separated ("subtasks, 0 votes") |
| Avatar | Circle; 24 px in lists, 48 px in posts, 128 px on profiles. Optional small 20 px badge circle at bottom-right (staff or group flair) |
| Role pills next to usernames | Outlined (white, #C8C8C8 border, small logo icon, 12px, e.g. "Staff") or filled (--sage-pill-ambassador-bg, white text, star icon, e.g. "Ambassador") |
| Card (.category-box-inner, homepage cards) | White, 1px #E7E7E7 border, 6px radius, 20px padding. 40 px square icon tile with 8px radius and pastel fill at the top, title 17px, description 14–15px |
| Card hover | Border #B0B0B0, shadow 0 5px 10px 0 rgba(0,0,0,0.12), transition: border-color .15s, box-shadow .15s. No movement |
| Big panel ("Recent highlights", "Top contributors") | White, 1px border, 16px radius, title 32px, list rows with 1px dividers, age at right in #888 |
| Contributor row | 48 px avatar with flair badge, username 16px, full name + title 13px truncated, post count right-aligned with "Posts" label |
| Stats row (hero) | Three columns: number 28px, label 13px, both white, about 200 px apart |
| Badge card (profile/badges) | White card, 1px border, 4px radius; 56 px coloured circle icon at left, title 22px, description 16/28px |
| Profile tabs | Icon + label, centred in four equal columns, active tab has a 2px tertiary underline and tertiary text |
| Topic timeline (right) | 1px grey vertical line, tertiary dot for current post, "1 / 35" bold, dates in #888 |
| Post actions | Heart + count at left (red heart love), right side: like and link icons in #B8B8B8 |
| Gated content banner | Full-width band in a pastel accent (#F0C6F3 on Asana) with a 4px accent top border, centred 32px heading, black pill CTA |
| Notice/announcement modal | White card, 8px radius, centred text 20px, black pill CTA, close × at top-left |
| Footer | Dark #0D0D0D, logo at left, five link columns (14–16px white links, 44 px row spacing), bottom row with copyright, social icons and app-store badges |

## Motion

Motion is deliberately quiet: short colour and shadow fades, instant buttons, no bouncing or sliding cards. The only showy animation on Asana is a seasonal mascot easter egg in their marketing header, which we leave out.

| Interaction | Animation | Timing |
| --- | --- | --- |
| Button hover / press | None (--d-button-transition: none) | Instant |
| Card hover | Border darkens + shadow appears | border-color .15s, box-shadow .15s |
| Input focus (search) | Border and focus ring | border-color .15s ease, box-shadow .15s ease |
| Topic row hover | Background to #F3F3F3 | Instant (Discourse default) |
| Sidebar link hover | Background #FAFAFA, text #3D3D3D | Instant |
| Pill / chip colour hover | | background-color 150ms ease, border-color 150ms ease, color 150ms ease |
| Link colour | | color .3s |
| Modals and overlays | Fade in | opacity 225ms |
| Tooltips / popovers | Fade | opacity .2s ease-in-out |
| Skip-to-content link | Slides in from above | top .3s ease-out |
| Sidebar collapse | Width | width .15s |
| Loading spinner | rotate-forever | 1s infinite linear + fadein 1s |
| Counters (optional) | Flip-clock digits for a stats or countdown banner (Asana uses @pqina/flip) | On load |
| Reduced motion | Wrap every non-essential animation in @media (prefers-reduced-motion: no-preference) | — |

Optional SAGE flourish that stays within this language: on load, fade the hero headline and stats up 8px over 300ms with a 60ms stagger. Nothing else moves.

## Pages

Each page keeps the header and sidebar; only the content column changes.

Homepage (custom, replaces the default list) — top to bottom:

1. Dark hero, full width of the content column. Left: two-line headline ("Collaborate with the" white / second line in gradient text), one-line subtitle 16px, search pill, two buttons (white "Ask a question", outline "View ideas"), stats row (three numbers from /about.json). Right: an illustration area — for SAGE an original diagram (e.g. SAGE knowledge graph: centre circle with 6 coloured 52 px rounded icon tiles connected by dashed 1px lines).
2. "Explore by product": five equal cards in a row (icon tile, title, two-line description). One per main category.
3. "Explore by role": four wider cards, with "See all →" link at the right of the heading.
4. "Community conversations": left 60% = "Latest" nav pill + topic list (10 rows) + outline "See all"; right 35% = "Monthly top contributors" panel (5 rows + outline "See more +").
5. Light-grey band (#F8F8F8) with two big panels side by side: "Recent highlights" and a second curated list (Asana: "Forum leaders tips"), each with 3–4 rows and an age column.
6. Dark "Community spotlight": three image cards (16:9 image with 8px radius, title 20px white, 2–3 lines of white description).
7. Pre-footer (dark, full bleed): 40px heading "Still have questions? We can help." and three white 16px-radius cards with title, grey description and a black arrow circle.
8. Footer (dark): logo, five link columns, bottom row.

Latest / category list — breadcrumb dropdowns + nav pills on one row, then the full-width topic list. Category pages add the category title and description above.

Categories page — grid of 357 × 160 white cards with centred names on a #F8F8F8 background.

Topic page — title 32px light, category pills under it, 1px divider. Each post: 48 px avatar, username 20px, role pill, user title in grey, date at right; body indented to the username; reactions row; 1px divider between posts. Timeline fixed on the right. For idea topics: a vote box at the left of the title (92 in a bordered square + black "Vote" pill).

User profile — 128 px avatar with flair, name 32px with a shield icon for staff, full name 24px, title, location, bio; a stats row (Joined, Last post, Seen, Views, Trust level, Groups, Following/Followers) with grey labels and black values; four icon tabs; "Top badges" panel with 3-column badge cards.

Badges page — same badge cards in a grid, grouped by type.

Search — large search field, results with 18px titles, category pill, excerpt in grey.

Mobile — header shrinks to logo + "Log in" pill + hamburger + search; hero padding 24px, headline 32px; every card row becomes one column; topic list hides the posters column.

## How to build it so upgrades never overwrite it

Build the whole look as one Discourse theme in themes/sage-forum/, not as a plugin. Your core guard already allows themes/sage-*/, and Discourse never touches that folder. I checked your fork (v2026.11.0): Discourse only auto-loads its own themes/foundation and themes/horizon (a fixed list, Theme::CORE_THEMES), so a sage-forum folder next to them is never overwritten or auto-installed. It also supports a custom homepage: theme modifier custom_homepage plus the custom-homepage plugin outlet.

| Piece | Where | Why |
| --- | --- | --- |
| Look and feel (colours, fonts, CSS, homepage, cards, footer) | Theme themes/sage-forum/ | Themes are the upgrade-safe way to change appearance |
| Small optional extras (e.g. an SAP top bar) | Separate theme components themes/sage-<name>/ | Can be switched on and off without touching the main theme |
| Server features (KUs, agent API) | Plugin plugins/discourse-sage/ | Only for things that need Ruby or database tables — not for design |

Folder layout for the theme

```
themes/sage-forum/
  about.json                 # name "SAGE Forum", component: false, color_schemes, modifiers {custom_homepage: true}
  settings.yml               # hero text, stats on/off, card lists, links — editable in admin
  common/common.scss         # imports below + :root tokens
  desktop/desktop.scss
  mobile/mobile.scss
  scss/_tokens.scss          # every value from this sheet, nothing hard-coded elsewhere
  scss/_base.scss  _header.scss  _sidebar.scss  _buttons.scss  _pills.scss
  scss/_topic-list.scss  _cards.scss  _topic.scss  _profile.scss  _footer.scss  _motion.scss
  javascripts/discourse/api-initializers/sage-forum.gjs
  javascripts/discourse/components/sage-homepage.gjs  sage-hero.gjs  sage-card-grid.gjs
    sage-conversations.gjs  sage-top-contributors.gjs  sage-highlights.gjs
    sage-spotlight.gjs  sage-prefooter.gjs  sage-footer.gjs
  assets/                    # licensed font files (woff2), original hero SVG, icon tiles
  locales/en.yml
  test/acceptance/           # QUnit tests: homepage renders, hero search works, cards link
```

Upgrade-safety rules

- Use only public extension points: plugin outlets (api.renderInOutlet), value transformers, the custom-homepage outlet, theme settings and CSS custom properties. Don't override core templates or components. api.modifyClass only if nothing else works, and keep it in one file with a comment.
- Prefer Discourse's own CSS variables (--d-button-*, --primary-*, --d-selected) over deep selectors. Keep every selector that targets Discourse markup in the matching partial, so an upgrade breaks in one obvious place.
- Get data from Discourse's existing JSON endpoints: /about.json (stats), /latest.json, /directory_items.json?period=monthly&order=post_count (top contributors), /c/<slug>/l/top.json. No new server code for the design.
- Never edit files outside themes/sage-*, and run sage/ops/check-core.sh before merging.

Install and update without clicking in admin

Add sage/ops/install_theme.rb that runs in the deploy after migrations: find the theme named "SAGE Forum", call RemoteTheme.import_theme_from_directory("themes/sage-forum", theme_id: <existing id or nil>), make it the default and enable its colour scheme. That is the same mechanism Discourse uses for its own themes, so every deploy picks up the latest theme from main. For local work, use the discourse_theme CLI (discourse_theme watch themes/sage-forum) for live reload against your dev site.

After each Discourse upgrade: run the theme's QUnit tests and a screenshot pass of the six pages (homepage, latest, category, topic, profile, mobile homepage) against the previous screenshots.

## Open questions for you

The sheet works with the defaults; these change the tokens, not the structure.

- [ ] Accent colour: SAP blue #0070F2 (default), or another SAGE brand colour?
- [ ] Hero gradient: the blue-to-violet default, or a different pair of colours?
- [ ] Font: can we bundle SAP's "72" font (via SAP's theming package), or use Inter?
- [ ] Top bar: do you want a thin SAP/SAGE bar above the header (like Asana's marketing nav), or just the forum header?
- [ ] Homepage content: what replaces "Explore by product" and "Explore by role" for SAGE — e.g. SAP product areas (BTP, CAP, ABAP…) and roles (developer, architect, consultant)?
- [ ] Hero illustration: an original SAGE diagram (knowledge graph with SAP product tiles), or something you already have?
- [ ] Role pills: which groups get pills next to usernames (e.g. "SAP Expert", "Agent", "Moderator")?

## Deliberate accessibility deviations

Two token values depart from the measured Asana values to meet WCAG AA (4.5:1) for
normal text. The sheet's originals failed AA-normal (passed only AA-large):

| Token | Sheet value | Shipped value | Reason |
| --- | --- | --- | --- |
| `--sage-table-head` | #888888 | #767676 | #888 on white = 3.54:1 (fails AA-normal). #767676 = 4.54:1. |
| `--sage-pill-ambassador-bg` | #FF584A | #D93B2E | White on #FF584A = 3.11:1 (fails AA-normal). White on #D93B2E = 4.55:1. |

Both are one-line edits in `scss/_tokens.scss`; revert them if the brand requires the exact
measured hues and the affected text is guaranteed to be large/bold.
