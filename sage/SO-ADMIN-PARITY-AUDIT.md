# SAGE Forum — Stack Overflow admin-feature parity audit

Maps every Stack Overflow admin/moderator/privilege feature to its Discourse
status, so we build only what core doesn't already give us.

**Status legend**
- ✅ **Built-in** — ships in Discourse core, enable via admin settings
- 🔌 **Plugin** — official/known Discourse plugin covers it
- 🟡 **Partial** — core does some of it; gap noted
- ❌ **Missing** — no core/plugin equivalent; would be custom work
- 🔍 **Verify** — likely built-in, confirm on our deployed version

> Source caveat: SO feature list from SE API (privileges, authoritative) +
> SO/Teams docs (~Jan 2026, live fetch was blocked). Discourse status from
> core-feature knowledge; items marked 🔍 need confirming on our instance.

---

## A. User management

| SO feature | Discourse | Notes |
|---|---|---|
| Deactivate / reactivate user | ✅ | Admin → Users → deactivate/suspend |
| Delete user | ✅ | Admin → Users → delete (anonymize option) |
| Bulk user actions | ✅ | Admin → Users bulk select |
| CSV import/export users | ✅ | `bin/rake` + admin export; invites CSV |
| Grant/revoke admin & moderator | ✅ | Admin → Users → grant admin/mod |
| User groups | ✅ | Admin → Groups (automatic + manual) |
| Invite users | ✅ | Admin → Invites, bulk invite |
| Suspend (timed/indefinite) | ✅ | Admin → Users → suspend, with reason |
| Silence user (post-level block) | ✅ | Discourse "silence" = read-only, finer than suspend |
| Annotate user record (mod notes) | 🔌 | **discourse-staff-notes** plugin |

## B. Authentication & access

| SO feature | Discourse | Notes |
|---|---|---|
| SAML 2.0 SSO | 🔌 | **discourse-saml** plugin |
| OIDC / OAuth2 SSO | ✅/🔌 | Core: Google/GitHub/etc; **discourse-openid-connect** |
| SCIM provisioning | ❌ | No core SCIM; would be custom or DiscourseConnect sync |
| DiscourseConnect (SSO bridge) | ✅ | Core — SAP IdP could bridge here |
| Password policy | 🟡 | Core has min length/complexity; less granular than IdP |
| 2FA enforcement | ✅ | Admin → settings, can require for groups |

## C. Content administration

| SO feature | Discourse | Notes |
|---|---|---|
| Manage tags (create/rename/merge/synonyms) | ✅ | Admin → tags; synonyms supported |
| Manage categories (SO "communities") | ✅ | Core categories + security |
| Content health / quality gate | 🟡 | Core: min post length, similar-topic nudge; no 0-100 score |
| Duplicate detection | ✅ | Core "your topic is similar to…" on compose |
| Blocklist (regex PII/credentials/profanity) | ✅ | Admin → "watched words" (block/censor/require-approval) |
| Articles / knowledge base | 🔌 | **discourse-kb** / solved + docs category pattern |
| Pin/feature content | ✅ | Pin topics, banner topic, featured |
| Mark answer as solution | 🔌 | **discourse-solved** (the Q&A accepted-answer) |
| Q&A voting on answers | 🔌 | **discourse-question-answer** / discourse-reactions |

## D. Moderation (the diamond-mod toolset)

| SO feature | Discourse | Notes |
|---|---|---|
| Flag queue | ✅ | Admin → Review queue (unified flags) |
| Flag types (spam/rude/custom/NAA) | ✅ | Core flag types + custom |
| Delete/undelete any post | ✅ | Mod post menu |
| Close/reopen topic | ✅ | Mod topic menu (SO "close" ≈ Discourse close) |
| Merge topics/posts | ✅ | Mod → merge topics, move posts |
| Move/migrate posts | ✅ | Move to category; cross-site needs manual |
| Lock post (edit lock) | ✅ | Mod → close + "prevent edits" |
| Convert answer↔comment / topic↔reply | ✅ | Move-post / "make into separate topic" |
| Protect question (new-user block) | 🟡 | Core: min trust level to reply per category |
| Delete all comments / bulk | ✅ | Review queue + bulk |
| Destroy spammer ("nuke") | ✅ | Admin → Users → delete + block, "delete all posts" |
| Moderator messages (official warn) | ✅ | Mod → "message user" + official warning flag |
| Review queue audits | 🟡 | Core review queue; no "review the reviewers" audit |
| Mod audit log | ✅ | Admin → Logs → staff action log |
| Review/flag/edit bans per user | 🟡 | Silence covers most; not per-queue granular |

## E. Reputation & privileges (SO's graduated powers)

| SO feature | Discourse | Notes |
|---|---|---|
| Reputation points | 🟡 | Discourse uses **trust levels** (TL0–TL4), not points |
| Graduated privileges by rep | ✅ | Trust levels gate posting/editing/flagging/wiki |
| Edit others' posts (rep-gated) | ✅ | TL3+ / wiki posts |
| Close/reopen votes | 🟡 | Core: TL3 can flag-to-close-ish; not SO vote model |
| Trust level analytics | ✅ | Admin → users by trust level |
| Badges | ✅ | Core badge system + custom badges |
| Custom awards (admin-granted) | ✅ | Custom badges granted manually |
| SME (subject-matter-expert by tag) | ❌ | No core equivalent; group-by-tag is closest |

## F. Analytics & reporting

| SO feature | Discourse | Notes |
|---|---|---|
| Usage dashboard | ✅ | Admin → Dashboard (users, posts, DAU/MAU, trends) |
| Time-to-answer / answer rate | 🟡 | Core has some; SO-specific metrics need custom report |
| Trending tags/content | ✅ | Admin dashboard + top/trending |
| CSV export of reports | ✅ | Most admin reports export CSV |
| Google Analytics | ✅ | Admin → settings → GA tag |
| Weekly email summary | ✅ | Admin digest + reports |

## G. Integrations

| SO feature | Discourse | Notes |
|---|---|---|
| Slack | 🔌 | **discourse-chat-integration** |
| MS Teams | 🔌 | discourse-chat-integration |
| GitHub | 🔌 | discourse-github |
| Jira / Confluence | 🟡 | via chat-integration/webhooks, no first-party |
| Webhooks | ✅ | Admin → API → webhooks |
| REST API + tokens | ✅ | Core API + user/admin API keys |
| MCP server | ❌ | Not in Discourse; custom |

## H. Branding / customization

| SO feature | Discourse | Notes |
|---|---|---|
| Logo (light/dark) | ✅ | Admin → settings; **our sage-forum theme** |
| Theme colors / appearance | ✅ | Theme + color schemes (our theme) |
| Site name / custom landing | ✅ | Settings + custom homepage (our theme) |
| Custom/system messages | ✅ | Admin → customize → text + banners |

## I. Data & billing

| SO feature | Discourse | Notes |
|---|---|---|
| Data export (full) | ✅ | Admin → backup + per-user export |
| Data retention | ✅ | Settings: auto-delete, anonymize |
| Audit log / history | ✅ | Staff action log + screened emails/IPs |
| Billing/seats | N/A | Self-hosted — not applicable |

## J. SE staff (network-wide) — N/A

Global account bans, create/close sites, infra, legal/GDPR. These are
SE-company-level; for a single self-hosted Discourse the admin already *is*
the top authority. Not applicable.

---

## Summary — what's actually missing

Most SO admin features map to Discourse ✅ built-in or 🔌 a known plugin.
The genuine gaps for SAGE Forum:

1. ❌ **SCIM provisioning** — if SAP IdP needs auto-deprovision (else DiscourseConnect covers SSO)
2. ❌ **SME (subject-matter-expert by tag)** — no core equivalent
3. ❌ **MCP server** — custom if wanted
4. 🟡 **Content-health score (0–100 gate)** — core has nudges, not a hard score
5. 🟡 **Reputation-points model** — Discourse uses trust levels; a points layer would be custom
6. 🟡 **SO-specific analytics** (time-to-answer, answer rate) — custom reports

Everything else: **enable, don't build.**

## Checklist — per feature (fill as we go)

### Enable (built-in / plugin — config only)
- [ ] Confirm trust-level gates configured (B, E)
- [ ] Review queue + flag types enabled (D) 🔍
- [ ] Staff action log reviewed (D, I) 🔍
- [ ] Watched words / blocklist populated (C)
- [ ] discourse-solved installed (Q&A accepted answer) (C)
- [ ] discourse-saml OR DiscourseConnect wired to SAP IdP (B)
- [ ] discourse-staff-notes (mod annotations) (A)
- [ ] discourse-chat-integration (Slack/Teams) (G)
- [ ] Admin dashboard reviewed for analytics coverage (F) 🔍

### Build (gaps)
- [ ] Decide: SCIM needed? (B) — scope if yes
- [ ] Decide: SME-by-tag feature? (E) — scope if yes
- [ ] Decide: reputation-points layer vs trust levels? (E)
- [ ] Decide: content-health hard score? (C)
- [ ] Decide: SO-specific analytics reports? (F)
- [ ] Decide: MCP server? (G)

### Verify on deployed instance
- [ ] Walk admin panel, confirm each ✅/🔍 is actually on in our version
