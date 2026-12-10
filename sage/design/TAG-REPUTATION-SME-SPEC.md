# Design spec — Tag-scoped reputation + auto-SME

**Status:** DRAFT
**New plugin:** `discourse-sage-reputation` (owned by @I763124 — you)
**Tracking:** sub-issue of #40 (SO admin parity audit)
**Supersedes:** the manual-only `SME-BY-TAG-SPEC.md` (this is the auto version)

> Delivers SO-parity gaps #2 (SME by tag) **and** #5 (reputation), tag-scoped.
> Built as a NEW plugin you own, reading signals from existing plugins
> (solved, post-voting, reactions) — zero edits to `discourse-gamification`
> (upstream/vendored) or `discourse-sage` (@I578095's). No ownership wall.

---

## 1. Why a new plugin (not reuse / not edit existing)

Investigated the installed plugins:

| Candidate | Verdict | Reason |
|---|---|---|
| `discourse-gamification` | **read the model, not the data** | Upstream/vendored (no CODEOWNERS owner); can't fork to add tags. Its `gamification_score_events` has **no topic_id** → no path to tags. |
| `discourse-post-voting` | **signal source** ✅ | SO up/down votes on answers. Enabled 2026-12-07. Votes tie to posts → topics → tags. |
| `discourse-solved` | **signal source** ✅ | Accepted answers. |
| `discourse-reactions` | **signal source** ✅ | Likes. |
| `discourse-sage` | **do not touch** | @I578095's. |

Conclusion: reputation **values/rules** are copied from the SO model;
the **signals** are read from solved/post-voting/reactions (they retain the
post→topic→tag link gamification discards). The new plugin owns the tag-scoped
ledger + SME logic. Nothing we don't own gets edited.

---

## 2. SO reputation point model (what we copy)

From SE-authoritative research. Per-**tag** (bucket each event by the topic's tags):

| Signal | Points to recipient | Source plugin |
|---|---:|---|
| Answer upvoted (post-voting) | +10 | post-voting |
| Answer downvoted | −2 | post-voting |
| Answer accepted (solved) | +15 | solved |
| Like/reaction received | +5 | reactions |
| Daily cap from votes | +200/day | (our accounting) |

Values live in site settings (tunable, SO defaults). A hardware-style
calibration knob: real forums need tuning the model can't predict.

---

## 3. Data model (all in the new plugin, owned)

```
sage_tag_reputation_events (append-only ledger)
  id, user_id, tag_id, points, reason (enum: vote_up/vote_down/accepted/reaction),
  source_type, source_id (the post/vote), created_at
  index (user_id, tag_id); unique (source_type, source_id, reason, user_id)

sage_tag_reputation_scores (rollup, recomputed)
  id, user_id, tag_id, score, event_count, last_event_at, updated_at
  unique (user_id, tag_id); index (tag_id, score)   # "top experts for tag"

sage_expertise (SME grants — from the earlier spec, now auto-fed)
  id, user_id, tag_id, granted_by_id (null = auto), auto (bool),
  created_at
  unique (user_id, tag_id)
```

Append-only ledger: votes retract, posts delete → must reverse exactly.
Uniqueness on (source, reason, user) makes event writes idempotent.

---

## 4. Backend

**Event capture** — Discourse event hooks (DiscourseEvent.on), NOT editing the
source plugins:
- `on(:post_voting_vote_created / _removed)` → write/reverse a vote event
- `on(:accepted_solution / :unaccepted_solution)` → accepted event
- `on(:reaction_created)` → reaction event
Each hook reads the post → topic → tags, writes one ledger row per tag.

**Scoring service** `DiscourseSageReputation::RecordEvent` (Service::Base)
- idempotent insert into the ledger
- enforce +200/day cap per user (count today's vote-sourced points)
- bump the rollup score for (user, tag)

**SME evaluation** `DiscourseSageReputation::EvaluateExpertise`
- after a score change, if score crosses `sme_threshold` → grant auto SME
- if score drops below (retraction/decay) → revoke auto SME (not manual grants)
- staff can still manually grant/revoke (auto=false records are sticky)

**Recompute job** (daily) — rebuild rollups from the ledger (self-heal drift),
re-evaluate SME grants. `Jobs::Scheduled`.

**Guardian** — manual grant/revoke staff-only; reads respect tag visibility.

---

## 5. API

```
GET    /sage-rep/experts/tag/:tag_name    -> SMEs for a tag (score-ranked)
GET    /sage-rep/experts/user/:username   -> tags a user is SME for + scores
GET    /sage-rep/leaderboard/:tag_name    -> top-N by tag score
POST   /sage-rep/experts    {user_id, tag_id}  -> manual grant (staff, 201)
DELETE /sage-rep/experts    {user_id, tag_id}  -> manual revoke (staff, 204)
```

POST→201, DELETE→204 (CLAUDE.md codes). Controllers delegate to services.

---

## 6. Frontend (ui-kit primitives, conventions skill)

1. **SME badge** on a poster — when SME for one of the topic's tags. Mount via a
   names-area post outlet. **NOT `post-metadata`** (blanked content earlier) —
   verify safe outlet on the deployed version.
2. **Tag expertise on profile** — "Expert in: hana, cap" with scores.
3. **"Ask an expert" topic rail** — SMEs for the topic's tags.
4. **Admin manual grant/revoke** — FormKit tag-chooser, staff route.
5. **Per-tag leaderboard page** — top scorers for a tag.

All strings translatable, Sentence case. WarpDrive model if store-backed
(warpdrive skill).

---

## 7. Site settings (new plugin, all tunable)

```yaml
sage_reputation_enabled:        false   # master
sage_rep_points_vote_up:        10
sage_rep_points_vote_down:      -2
sage_rep_points_accepted:       15
sage_rep_points_reaction:       5
sage_rep_daily_cap:             200
sage_sme_threshold:             100     # tag score to auto-grant SME
sage_sme_show_badges:           true
sage_sme_show_topic_rail:       true
```

Off by default — merging changes nothing until enabled.

---

## 8. Testing

**RSpec:** ledger idempotency; daily cap; each event hook (vote/accept/reaction
+ their reversals); EvaluateExpertise threshold up/down; manual vs auto grant
precedence; request specs (staff gate, 201/204, tag visibility); N+1 on topic
SME lookup.
**QUnit:** badge renders only for SME posters; leaderboard; admin grant flow.

One runnable check per non-trivial path (ponytail): the daily-cap and the
retract-reverses-score paths are the money logic — assert them explicitly.

---

## 9. Build order

1. Plugin scaffold + CODEOWNERS line `/plugins/discourse-sage-reputation/ @I763124`
2. Migrations + models + specs
3. Event hooks + RecordEvent service + daily cap + specs
4. EvaluateExpertise + recompute job + specs
5. Controller + routes + request specs
6. Frontend: badge → profile → topic rail → admin → leaderboard (+ QUnit)
7. Settings, translations, lint, screenshots

Estimate: **~5–6 days.**

---

## 10. Risks / open items

- **post-voting per-category** — enabled globally 2026-12-07; must be on for the
  categories where SME matters, or there are no vote signals there.
- **Outlet safety** — badge must avoid `post-metadata`.
- **Decay** — SO rep doesn't decay; sage's KU confidence does. Decision: tag rep
  does NOT decay in v1 (SO-faithful). Revisit if stale experts become a problem.
- **Overlap with discourse-sage KU/verifiers (#22–24)** — this plugin is
  independent (reads posts/votes, not KUs), so no collision. If the team later
  wants KU-authorship to feed rep, that's a v2 bridge — and would touch
  @I578095's domain, so deferred.
- **Trust levels** — orthogonal; we do not touch Discourse TLs.
