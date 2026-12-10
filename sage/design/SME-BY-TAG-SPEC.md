# Design spec — Subject-Matter Experts (SME) by tag

**Status:** DRAFT for review by plugin owner @I578095
**Plugin:** `discourse-sage` (owned by @I578095 per CODEOWNERS)
**Tracking:** sub-issue of #40 (SO admin parity audit)
**Author:** @I763124 (proposing; needs owner sign-off before implementation)

> Closes SO-parity gap #2 (SME by tag). Stack Overflow Teams marks users as
> subject-matter experts per tag, shown on profiles and used to route questions.
> Discourse has no core equivalent. This spec covers the **manual** model
> (admin/mod designates experts); auto-SME is a documented Phase 2, gated on a
> reputation system Discourse lacks.

---

## 1. Scope

### In scope (Phase 1 — manual)
- An admin/moderator can mark a user as an SME for one or more tags.
- SME status is visible: badge on the user's posts and profile, within SME tags.
- List endpoint: "who are the SMEs for tag X" / "what tags is user Y an SME for".
- Admin UI to grant/revoke.
- Surfacing: on a topic tagged with an SME tag, show its SMEs ("Ask an expert").

### Out of scope (Phase 2+ — documented, not built)
- **Auto-SME** by reputation threshold — Discourse uses trust levels, not SO-style
  points. Requires the reputation-points layer (SO-parity gap #5) first. Noted
  as a dependency; not designed here.
- Inactivity-based demotion, tag exclusion lists, SME retention policies —
  SO Teams has these; defer until manual SME is in use.

### Non-goals
- No change to Discourse trust levels or permissions model.
- No new posting/moderation powers for SMEs (badge + routing only, Phase 1).

---

## 2. Data model

New join model: a user is an SME for a tag, granted by someone, at a time.

```
SageExpertise (table: sage_expertises)
  id            bigint pk
  user_id       bigint  not null  -> users
  tag_id        bigint  not null  -> tags
  granted_by_id bigint  not null  -> users (admin/mod who granted)
  created_at    timestamp
  updated_at    timestamp

  unique index (user_id, tag_id)        # one SME record per user+tag
  index (tag_id)                        # "SMEs for this tag"
  index (user_id)                       # "tags this user is SME for"
```

Why a join model, not a user field or group: SME is a per-(user,tag) fact with
provenance (who granted). Discourse groups are per-group, not per-tag, so they
don't fit. Tags and Users are core models — we only add the join.

**Migration:** standard `create_table`, FKs via index (Discourse convention:
no DB-level FK constraints, app-enforced). Reversible. See
`.skills/discourse-migration` before writing.

---

## 3. Backend

### Model
`DiscourseSage::SageExpertise < ActiveRecord::Base`
- `belongs_to :user`, `belongs_to :tag`, `belongs_to :granted_by, class_name: "User"`
- validations: presence of user/tag/granted_by; uniqueness of (user_id, tag_id)
- scopes: `for_tag(tag)`, `for_user(user)`

### Service (business logic — per discourse-service-authoring)
`DiscourseSage::GrantExpertise` (Service::Base)
- params: `user_id`, `tag_id`, `guardian` (actor)
- policy: actor must be staff (`guardian.is_staff?`)
- model step: find user + tag (fail if missing)
- step: `find_or_create` the SageExpertise, set granted_by = actor
- returns the record

`DiscourseSage::RevokeExpertise` (Service::Base)
- params: `user_id`, `tag_id`, `guardian`
- policy: staff only
- step: destroy the record (idempotent — no-op if absent)

Guardian: staff-only for grant/revoke. Reuse `user.guardian`, not `Guardian.new`.

### Serializer
Extend where SME needs to show:
- `PostSerializer` / `BasicUserSerializer`: add `sage_expert_tags` (array of tag
  names the poster is SME for) — **only computed when the post/topic has SME
  tags**, to avoid N+1 on every post. Preload via a topic-level batch.
- Guard behind a site setting (see §6) so it's off until enabled.

### N+1 guard
"SMEs for a topic" must not query per-post. Compute once per topic: load all
SageExpertise rows for (topic's tags) in one query, map user_id -> tags, pass
down. Document this in the serializer.

---

## 4. API

Namespaced under the plugin, staff-gated for writes, public-ish for reads
(respecting tag visibility via guardian).

```
GET    /sage/experts/tag/:tag_name      -> list SMEs for a tag
GET    /sage/experts/user/:username     -> list tags a user is SME for
POST   /sage/experts                    -> grant   {user_id, tag_id}   (staff)
DELETE /sage/experts                    -> revoke  {user_id, tag_id}   (staff)
```

- POST returns **201** with the record (CLAUDE.md HTTP codes).
- DELETE returns **204 No Content** (successful removal, no body).
- Writes: staff-only via guardian in the controller, enforced again in service.
- CSRF: standard Discourse controller protection (POST/DELETE).
- Reads: respect tag guardian (don't leak SMEs of hidden tags).

Controller delegates to the services — no business logic in the controller.

---

## 5. Frontend

Build from ui-kit primitives (CLAUDE.md). TypeScript for platform-level,
JS/Glimmer for business logic. Use the frontend-conventions + warpdrive skills.

### Components
1. **SME badge** — small pill/icon next to a poster's name when they're an SME
   for one of the current topic's tags. Tooltip: "Subject-matter expert: <tags>".
   Mounts via a post-area plugin outlet (NOT `post-metadata` — that outlet
   blanked content earlier; use `post-avatar` or a names-area outlet, verify
   the correct one against the deployed Discourse version).
2. **Topic SME rail / "Ask an expert"** — on a topic with SME tags, list the
   SMEs. Mount in a topic-above / sidebar outlet.
3. **Admin assign UI** — in the user admin page or tag page: a tag-chooser to
   grant/revoke SME for that user. Staff-only route. FormKit for the form.

### Data layer
WarpDrive-backed model for SageExpertise if we expose it to the frontend store
(see discourse-warpdrive-models skill). Otherwise a thin service calling the
API. Decide at build time based on how reactive the admin UI needs to be.

### Translations
All strings translatable, Sentence case, placeholders not split strings.
`sage.sme.badge_title`, `sage.sme.ask_expert`, `sage.sme.grant`, etc.

---

## 6. Site settings

```yaml
sage_sme_enabled:            default false   # master toggle
sage_sme_show_badges:        default true    # badge on posts (if enabled)
sage_sme_show_topic_rail:    default true    # "ask an expert" on topics
```

Everything off by default (`sage_sme_enabled: false`) so merging doesn't change
behavior until an admin turns it on. Matches the theme-install-off pattern.

---

## 7. Testing

**RSpec** (discourse-writing-rspec-tests skill):
- model: validations, uniqueness, scopes
- service: GrantExpertise/RevokeExpertise — staff policy, find_or_create,
  idempotent revoke, missing user/tag failure
- request: all 4 endpoints — staff-gated writes (403 for non-staff), 201/204
  codes, read visibility respects tag guardian

**QUnit** (discourse-writing-js-tests skill):
- SME badge renders only for SME posters on SME-tagged topics
- admin grant/revoke flow
- topic rail lists correct SMEs

**N+1:** a request spec asserting topic-with-N-posts issues O(1) SME queries.

---

## 8. Build order (if approved)

1. Migration + model + model spec
2. Services + service specs
3. Controller + routes + request specs
4. Serializer extension + N+1 guard + spec
5. Site settings
6. Frontend: badge → topic rail → admin UI (+ QUnit each)
7. Translations, lint, screenshots

Phase 1 estimate: **~2–3 days** of focused work, assuming the plugin owner
approves the data model and the feature living in `discourse-sage`.

---

## 9. Open questions for the plugin owner (@I578095)

1. **Model placement** — SageExpertise in `discourse-sage`, or a separate plugin?
2. **Data model** — join table as proposed, or do you want SME as a tag-group /
   group-membership derivation instead?
3. **Serializer strategy** — extend core PostSerializer (plugin-modifier), or a
   separate endpoint the frontend calls per topic?
4. **Does any of this overlap** with KU/mechanisms work already planned in the
   plugin (issues #22–24)? SME might intersect the "verifiers" concept.
5. **Phase 2 auto-SME** — is a reputation-points layer on the roadmap, or should
   SME stay manual indefinitely?

---

## 10. Dependencies & risk

- **Reputation system (gap #5)** — only if auto-SME (Phase 2) is wanted. Phase 1
  has no such dependency.
- **Plugin ownership** — @I578095 must approve; this is a feature in their module.
- **Outlet choice** — the `post-metadata` outlet caused blank post bodies in the
  theme earlier; the SME badge must use a verified-safe outlet.
- **Trust-level model mismatch** — SME is orthogonal to trust levels; we are NOT
  reconciling SO reputation with Discourse trust levels in Phase 1.
