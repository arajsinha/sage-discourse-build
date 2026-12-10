# SAGE on Discourse: Implementation Plan

Version 1 · 30 Nov 2026 · owner: Abhishek

This file is written for coding agents. Read How to use this file and Rules for every agent first, then go only to your own workstream (A, B or C). Never do work that belongs to another workstream.

## How to use this file
Find your workstream:
A: Platform and data (Abhishek): fork, CI, environments, Kyma, Stack Overflow import, KU loading.
B: Discourse plugin (Roshan): plugins/discourse-sage.
C: Mechanisms service and quality (Aryan): sage/mechanisms, sage/bench.
Read sections 1 to 5 (goal, keep/drop, contracts, layout, rules). They apply to everyone.
Work through your own task list in order. Each task has How and Done when. A task is done only when every "Done when" check has passed and its evidence is saved to sage/results/<task-id>.md. The evidence is the commands run, their output and the numbers.
Tick the task's box in this file only after the evidence exists.
If you need something from another workstream, use the contract and its mock (section 3). Never wait for, or edit, another workstream's code.

## 1. Goal and target architecture

We rebuild SAGE as a single store on a fresh fork of Discourse. Three people build in parallel through December. The result goes to one team on 11 Jan 2027 (Ring 2).

The finished system has four parts:

Discourse (fork, core unmodified). Forum, moderation, review queue, tags, solved answers, human search (Discourse AI), IAS login, and the native MCP server with OAuth.
discourse-sage plugin (B). Knowledge-unit (KU) tables on posts, plus a full-precision vector(384) HNSW index for agent search. Permission filtering through the Guardian on every read, event hooks, the agent REST API and the MCP tools.
sage-mechanisms service (C). Python and stateless, with no database. It holds the judge with abstention, intake (SAP gate, distill, dedup decision), evidence, confidence and supersede rules, and the edit classifier.
Platform (A). Postgres with pgvector, Redis, Sidekiq, the bge-small embedder, AI Core access, Kyma deployment, and the importers.

```
People (browser, IAS) ──▶ Discourse core (unchanged) ──hooks──▶ discourse-sage plugin (B)
Agents (Joule, Claude Code, MCP+OAuth) ─────────────────────────▶ discourse-sage plugin (B)
                                                                         │ HTTP (contract C1)
                                                                         ▼
Postgres+pgvector, Redis, Sidekiq (A) ◀── Discourse + plugin      sage-mechanisms (C) ──▶ bge-small embedder, AI Core gpt-5-mini
        ▲
Import (A): Stack Overflow archive + today's SAGE KUs
```

What "working" means:

An agent in Joule or Claude Code searches through Discourse's MCP and gets the same answers SAGE gives today, or an honest "no answer".
A post hidden by a moderator stops reaching agents on the very next search.
A new answer is checked for duplicates before it lands in the review queue.

## 2. What we keep, port and drop

Sizes come from a code review of ~/projects/SAGE on 30 Nov 2026. SAGE is read-only source material: copy from it, never commit to it.

| Today in SAGE | Size | Decision | Owner |
|---|---|---|---|
| Mechanisms in sap_cq_ext (judge, retrieval, intake, evidence, confidence, supersede, flag/confirm, usage ledger) | ~4,500 lines | Port to a stateless service | C |
| Forum features in sap_cq_ext (questions, articles, comments, votes, bookmarks, collections, notifications, follows, badges, users, roles, catalog, analytics) | ~13,000 lines | Drop; Discourse has them | nobody |
| Stack Overflow import and nightly sync (sap_cq_ext/soimport/) | ~4,300 lines | Rewrite for Discourse, reusing the mapping and HTML-to-markdown rules | A |
| IAS auth and plumbing in sap_cq_ext | ~2,900 lines | Drop; Discourse handles login. Reuse the IAS token pieces from branch feat/discourse-cq-plugin only if needed | B |
| SAGE React UI (cq/server/public-web) | ~38,000 lines | Drop; Discourse is the UI | nobody |
| Upstream cq server and SDK | ~3,500 lines | Drop; keep only the confidence constants from cq/schema/scoring.values.json (start 0.5, confirm +0.1, flag −0.15, range 0 to 1) | B |
| Experiment plugin SAGE/experiment/sage-discourse-plugin/discourse-sage | ~370 lines | Start from it | B |
| MCP connector SAGE/mcp/ | ~1,000 lines | Replace with Discourse-native MCP tools of the same names and shapes | B |
| Benchmarks (SAGE/bench/bench_128.py, SAGE/bench/writeback/run_bench.py) and the existing KU corpus | n/a | Keep; they are the acceptance tests | C (bench), A (data) |

SAGE stays live and unchanged for the December OCTO pilot. It is retired only after the gates in section 9 pass.

## 3. Contracts (frozen on 1–2 Dec)

The three workstreams are independent because they talk only through five contracts in contracts/ at the root of the fork. All three people write them together on 1–2 Dec, then they are frozen.

Build against the contract and a mock of the other side, never against someone else's unfinished code.
A contract changes only through a pull request that all three approve, with a version bump (v1 → v2). Agents must never edit contracts/ on their own.

| Contract | File(s) | Written by | Used by | Mock that unblocks the user |
|---|---|---|---|---|
| C1 Mechanisms API | contracts/mechanisms.openapi.yaml | C | B | Prism mock from the OpenAPI file, plus 20 recorded request/response pairs in contracts/fixtures/mechanisms/ |
| C2 Data schema | contracts/schema.sql | B | A | psql -f contracts/schema.sql on an empty Postgres |
| C3 Agent API and MCP tools | contracts/agent-api.openapi.yaml, contracts/mcp-tools.json | B | C, agents | Prism mock of the agent API, for the benchmark harness |
| C4 Import bundle | contracts/import-bundle.schema.json, contracts/fixtures/sample/ | A | A, B, C | 50-KU sample bundle with vectors, taken from today's SAGE database |
| C5 Runtime settings | contracts/runtime.md | A | everyone | none needed; it is a list of names |

### C1 Mechanisms API (HTTP, JSON, prefix /v1)

No endpoint touches a database; all inputs arrive in the request. The shapes below are the starting proposal; the frozen versions are whatever lands in contracts/mechanisms.openapi.yaml.

| Endpoint | In | Out |
|---|---|---|
| POST /v1/embed | `{kind: "query" \| "ku", text?, ku?: {summary, detail, action, domains, languages, frameworks}}` | vector |
| POST /v1/judge | {query, candidates: [{id, summary, detail, action, domains, similarity}] (≤20)} | {abstained: bool, kept: [{id, rank}]} |
| POST /v1/intake/gate | {text, tags} | {sap_relevant: bool, reason} |
| POST /v1/intake/distill | {question, answer, tags} | {summary, detail, action, domains, languages, frameworks} |
| POST /v1/intake/decide | {draft, neighbours: [{id, distance, summary, detail, action}]} | `{decision: "create" \| "merge" \| "reject", ...}` |
| POST /v1/edits/classify | {before: {fields}, after: {fields}} | `{overall, per_field: {field: "cosmetic" \| "substantive"}}` |
| POST /v1/confidence | {stored, evidence[], flags[], confirmations, now} | {effective, freshness, contested} |
| GET /v1/health | none | {ok: true} |

### C2 Data schema

The schema covers these tables:

sage_knowledge_units: one row per KU, with post_id pointing at a Discourse post, plus status, confidence and evidence.
sage_ku_versions: immutable versions, with per-field hashes.
sage_ku_events: append-only event log.
sage_confirmations and sage_flags: at most one counted action per user per KU.
sage_ku_embeddings: vector(384) with an HNSW cosine index.

The agent index must never use Discourse AI's binary-quantized index. plugins/discourse-ai/lib/embeddings/schema.rb shows it is binary-quantized. Start from the experiment plugin's SageFullParitySchema migration.

### C3 Agent API and MCP tools

The tools are search_knowledge, propose, confirm, flag and get_stats. Names, arguments and response fields are copied from SAGE/mcp/mcp_server.py, so Joule and Claude Code need no change. The REST twin lives under /sage/api/v1/. Every call runs as the calling user.

### C4 Import bundle

The bundle is gzipped JSON lines with five record types:

users
tags
topics
posts, with accepted-answer marks
kus: fields, status, confidence, evidence, supersede links, source Stack Overflow ids and vector

### C5 Runtime settings

| Setting | Value or form |
|---|---|
| Mechanisms service port | :8090 |
| Embedder port | :18080 |
| Service URLs | SAGE_MECHANISMS_URL, SAGE_EMBEDDER_URL |
| AI Core credentials | AICORE_* variables, read from a file given by SAGE_AICORE_ENV |
| Orchestration deployment | pinned to d4de8e15737d9e06 |
| Judge candidates | JUDGE_TOP_N=20 |

Secret values never go in the repo.

## 4. Repository layout and ownership

Each folder has exactly one owner, and nobody commits to another owner's folder. Discourse core stays byte-identical to the pinned upstream tag; a CI guard fails any pull request that touches it.

| Folder | Owner | Contents |
|---|---|---|
| contracts/ | all three | C1–C5 and fixtures. Changes need three approvals |
| deploy/ | A | Dockerfile, Kyma manifests (web, Sidekiq, Postgres with pgvector, Redis, embedder, mechanisms), APIRule, CI image builds |
| sage/import/ | A | Stack Overflow → Discourse importer, KU loader, nightly sync, C4 bundle builder |
| sage/ops/ | A | Site settings as code, runbooks |
| plugins/discourse-sage/ | B | The plugin and its rspec and JS tests |
| sage/mechanisms/ | C | The Python service, its Dockerfile and its tests |
| sage/bench/ | C | Benchmarks pointed at C3, baseline, acceptance suite |
| sage/results/ | everyone | Evidence files, one per task: sage/results/<task-id>.md |
| everything else (Discourse core) | nobody | Untouched. Update only by merging upstream releases |

Branches: work on ws-a/<topic>, ws-b/<topic> or ws-c/<topic>. Open small pull requests into main at least twice a week, each reviewed by one of the other two people. The gh-pages branch is only for the website; never commit to it.

## 5. Rules for every agent
Stay in your folders (section 4). Never edit Discourse core, contracts/ or another workstream's folder.
SAGE is read-only. Copy code from ~/projects/SAGE; never commit there. Don't call the live Kyma SAGE (cq.c9ff5e0.kyma.ondemand.com, namespace sapq) except for read-only baseline benchmarks.
No commits to main or gh-pages, and no pushes, without your human's approval. Pull requests only.
Secrets: read AI Core and IAS credentials from the file in SAGE_AICORE_ENV or from the environment. Never print, log or commit their values. If they are missing, use the C1 mock and mark the affected tasks blocked, not done.
Copy constants from source, never from memory. That covers confidence values, dedup distance bands, JUDGE_TOP_N and the embed recipe.
Read dataset sizes from the dataset files. The out-of-scope count differs between documents (28 or 33); use what SAGE/bench/dataset/eval_128.json says.
Agent search uses the plugin's own vector(384) HNSW index, never Discourse AI's quantized index.
Every agent read goes through the Guardian scope (B2). A KU whose post is hidden, deleted or unlisted, in a private category, or suspended, must never be returned.
Don't touch Docker containers you didn't create. Name new ones sage-<ws>-<purpose>.
Stop and report instead of improvising when:
a contract seems wrong
Discourse core seems to need a change
a "Done when" check fails twice after a reasonable fix
any data mapping is ambiguous for more than 1% of records
Every decision this file doesn't cover goes in sage/DECISIONS.md, with its date, workstream and reason.

## 6. Workstream A: platform and data (Abhishek)

A delivers a running Discourse, locally and on Kyma, filled with the Stack Overflow archive and today's KUs. That is about 15 person-days. A needs nothing from B or C: the KU tables come from contracts/schema.sql, and the mechanisms service is the C1 mock until integration.

- [ ] A1 Fork and CI (1.5 days) How: fresh fork with an upstream remote pinned to a Discourse release tag. CI jobs: plugin rspec, mechanisms pytest, image builds, and a guard that fails any PR changing files outside the owned folders. Done when: a test PR touching app/ fails CI, and one touching plugins/discourse-sage/ passes.
- [ ] A2 Local dev environment (1.5 days) How: one command (make dev) brings up Discourse, Postgres with pgvector, Redis, Sidekiq, the bge-small embedder (same model revision as SAGE/embedder/) and the C1 mock. Done when: /srv/status returns ok; SELECT extname FROM pg_extension includes vector; the embedder returns 384 floats; a teammate boots it from a clean clone in under 30 minutes.
- [ ] A3 Site settings as code (1.5 days) How: a script in sage/ops/ sets the site configuration: categories; tag groups (domain, language, framework, pattern; staff-only tag creation); trust levels, with wiki edit at TL2; discourse-solved; the agents group and bot accounts; Discourse AI embeddings for human search only, pointed at the embedder; IAS OIDC (discourse-openid-connect). Done when: running the script twice produces no changes the second time.
- [ ] A4 Stack Overflow importer (4 days) How: build on Discourse's migrations/ importer. Source: the SO export (~42k Q&A). The mapping: users → IAS emails (unmatched users become staged users); tags → through the SAGE taxonomy map (SAGE/sap_cq_ext/src/sap_cq_ext/taxonomy.py); questions → topics, answers → posts, accepted answers → solved, votes → likes. Reuse the rules from soimport/mapping.py and soimport/htmlmd.py. Store SO ids in custom fields. Done when: counts of users, topics, posts and accepted answers match the export; 30 random spot checks are correct; a rerun creates nothing new.
- [ ] A5 KU loader (2 days) How: read today's KUs from the SAGE database (read-only), write a C4 bundle, and load it into the C2 tables, linked to imported posts by SO id. Vectors are copied, not recomputed. Done when: the KU count matches SAGE; zero KUs lack a live post; for 50 random KUs, cosine to a fresh embed of the same text is at least 0.999.
- [ ] A6 Sample bundle (0.5 days, due 2 Dec) How: 50 KUs with vectors, their posts and users, written to contracts/fixtures/sample/. Done when: B and C load it without help.
- [ ] A7 Nightly Stack Overflow sync (1.5 days) How: until cutover, new SO questions and answers flow into Discourse every night, ported from soimport/nightly_sync.py and soimport/diff_runner.py. Done when: a dry run lists the diff, and a second run right after finds zero changes.
- [ ] A8 Kyma deployment (3 days) How: manifests in deploy/ for web, Sidekiq, Postgres with pgvector, Redis, embedder and mechanisms, based on SAGE/k8s/. Add the APIRule, IAS login, secrets, nightly backups and the MCP OAuth client. Deploy to a staging namespace first. Done when: staging answers /srv/status through the APIRule; an IAS login works; a backup restores into a scratch database.

Handover: a staging Discourse on Kyma with the full archive and KUs loaded, plus make dev.

## 7. Workstream B: Discourse plugin (Roshan)

B delivers plugins/discourse-sage. It turns Discourse posts into knowledge units that agents can search and write, behind Discourse's own permissions. That is about 15 person-days. B needs nothing from A or C: data comes from the C4 sample bundle, and every mechanisms call goes to the C1 mock in tests.

- [ ] B1 Skeleton, schema and login check (1.5 days) How: start from SAGE/experiment/sage-discourse-plugin/discourse-sage. Write migrations that match contracts/schema.sql exactly, plus models, settings and a loader for the sample bundle. In week 1, also confirm that Discourse MCP OAuth works with IAS login. Done when: migrations run up and down; a CI check shows schema.sql and the migrated database match column for column; the sample loads; the IAS + MCP OAuth result is written in sage/DECISIONS.md.
- [ ] B2 Permissions (Guardian) (2 days) How: one scope, visible_kus_for(user), used by every read. It excludes KUs whose post is hidden, deleted or unlisted, in a category the user can't see, or suspended or superseded. Done when: a permission spec matrix passes for hidden, deleted, private category, suspended and anonymous user.
- [ ] B3 Agent search (2.5 days) How: Embed the query (C1 /embed); take the top 20 from the sage_ku_embeddings HNSW index, inside the visible scope; call /judge; group answers by question; apply /confidence; log a usage event. Done when: specs pass against the C1 mock; EXPLAIN shows the HNSW index in use; plugin time is under 200 ms per search, excluding the judge.
- [ ] B4 Write path (3 days) How: propose runs gate → distill → embed → nearest neighbours → decide. Create: post a reply as the user's agent bot and queue it as a reviewable. Merge: add evidence to the existing KU. Reject: return the reason. confirm and flag count once per user and write an event. Confidence uses the constants from scoring.values.json. Done when: specs cover create, merge, reject, a duplicate confirm and flag, and the confidence arithmetic.
- [ ] B5 Discourse event hooks (2 days) How: Post edited: call /edits/classify and write a new version (a substantive change resets confidence to the prior, and the old version still resolves (KU-123@v2)). Accepted solution: counts as a confirm. Post hidden or deleted: the KU is suspended. Post recovered: the KU is restored. Done when: there is one spec per hook, and a hidden post is gone from the very next search.
- [ ] B6 MCP tools and agent API (2 days) How: register_mcp_tool for the five tools, with OAuth scopes, plus the REST twin under /sage/api/v1/, exactly per C3. If B1 found that MCP OAuth can't use IAS, the fallback is the existing Python connector pointed at /sage/api/v1/ with user API keys. Done when: a contract test diffs the tool schemas against contracts/mcp-tools.json with zero differences, and Claude Code connects to local Discourse MCP and runs all five tools.
- [ ] B7 Knowledge panel in the UI (1.5 days) How: on KU topics, a panel showing confidence, evidence tier, version, and the confirm and flag buttons. Reuse the KU rail from branch feat/discourse-cq-plugin, without its cq client. Done when: JS tests pass, and screenshots exist of the panel in light and dark themes.
- [ ] B8 Admin and audit (0.5 days) How: an admin page with KU counts, pending reviews and the event log. Every agent action appears in the staff action log as the real user. Done when: an agent flag appears in the staff log under the correct user.

Handover: the plugin installs on any Discourse with one line in the build, and passes its full test suite against the C1 mock.

## 8. Workstream C: mechanisms service and quality (Aryan)

C delivers sage/mechanisms, the stateless Python service that carries SAGE's quality, and owns the benchmarks that prove the new system matches today's. That is about 15 person-days. C needs nothing from A or B: inputs come from the sample bundle and the existing SAGE tests, and the benchmark harness runs against the C3 mock until integration. Source code to port lives under SAGE/sap_cq_ext/src/sap_cq_ext/ and SAGE/mcp/; matching tests are in SAGE/sap_cq_ext/tests/.

- [ ] C1 Service skeleton (1 day) How: a FastAPI app matching contracts/mechanisms.openapi.yaml, settings per C5, the AI Core orchestration client, a Dockerfile and /v1/health. Done when: a schemathesis contract test passes, and the image builds in CI.
- [ ] C2 Embedding (0.5 days) How: /v1/embed with the exact recipe from intake/embed_recipe.py, calling the bge-small embedder. Done when: for the 50 sample KUs, cosine to the stored vector is at least 0.999.
- [ ] C3 Judge (2 days) How: port retrieval/judge.py, keeping its timeout and retry fixes. Candidates arrive in the request. Done when: ported tests pass (including test_judge_timeout_225), and 20 recorded judge calls replay with the same keep/abstain decision.
- [ ] C4 Intake (3 days) How: port intake/ (gate, distill, decide, config) and the orchestration from services/intake.py, with neighbours passed in. Keep today's distance bands. Done when: ported test_intake, test_distill and test_embed_recipe pass. Run offline on SAGE/bench/writeback/dataset/graded.json, dedup is at least 29/30 and reject is 6/6.
- [ ] C5 Evidence and confidence (2 days) How: port services/evidence.py, retrieval/confidence.py, the supersede rules and mcp/governance.py (effective confidence, freshness, contested). Done when: the ported test_confidence, test_evidence_* and test_flagconfirm pass, and outputs match SAGE for 30 recorded KUs.
- [ ] C6 Edit classifier (1.5 days) How: new code. Judge each changed field as cosmetic or substantive. Tags follow fixed rules: a domain tag added is substantive, one removed is scope-narrow, and a pattern tag change is metadata. Done when: on a hand-labelled set of 40 edits, at least 36 are classed correctly, and every tag rule is exact.
- [ ] C7 Benchmarks and baseline (3 days) How: add --target sage-live and --target discourse to bench_128.py and writeback/run_bench.py; record today's baseline from live SAGE (read-only, IAS token through SAGE/mcp/ias_auth.py); write the end-to-end acceptance suite: search, propose, confirm, flag, and hide-then-search. Done when: sage/bench/baseline.json is committed, and the harness and acceptance suite run green against the C3 mock.
- [ ] C8 Mocks for B (0.5 days, first cut due 2 Dec) How: recorded C1 request/response pairs and a Prism config, refreshed as C3–C6 land. Done when: B's suite runs against them with no live AI Core.
- [ ] C9 Load and latency (1.5 days) How: a concurrency probe (from SAGE/bench/concurrency_probe.py) at 10 and 25 parallel searches; tune the judge timeout and retry. Done when: with the real judge, p50 search is under 5 s, p95 is under 9 s, and no request is lost.

Handover: the mechanisms image passes its tests and contract check; the baseline numbers and the acceptance suite are ready.

## 9. Timeline

| Dates | All | A (Abhishek) | B (Roshan) | C (Aryan) |
|---|---|---|---|---|
| 1–2 Dec | Agree and freeze contracts C1–C5 | A6 sample bundle | | C8 first mocks |
| 2–7 Dec | | A1, A2, A3 | B1, B2 (3–9 Dec), with B3 started | C1, C2, C3 (3–8 Dec) |
| 7–15 Dec | | A4, A5 (7–14 Dec) | B3, B4, B5 (9–15 Dec) | C4, C5, C6 (8–15 Dec) |
| 14–18 Dec | | A7, A8 | B6, B7, B8 | C7, C9 |
| 21–23 Dec | Buffer, fixes, merge to main | | | |
| 24 Dec – 1 Jan | Holidays | | | |
| 4–8 Jan | Integration week (section 10) | | | |
| 11 Jan | One team on Discourse (Ring 2) | | | |

A short sync every Monday checks progress against this table. Nobody waits on anyone in between.

## 10. Integration week (4–8 Jan) and acceptance gates

Integration is configuration only: mock URLs are swapped for the real services, and nobody rewrites code against someone else's work.

Day 1 (all): A deploys staging with the plugin built into the image and the mechanisms service beside it. SAGE_MECHANISMS_URL switches from the mock to the real service.
Day 2 (C leads): run the acceptance suite end to end. Each failure goes to the owner of the folder where it sits.
Day 3 (C leads): run bench_128 and the writeback bench with --target discourse, and compare with the baseline.
Day 4 (B leads): permission and moderation checks, then Joule and Claude Code through Discourse MCP with real IAS users.
Day 5 (A leads): load test on staging, write sage/results/GATE_REPORT.md, go or no-go for 11 Jan.

| Gate | Pass mark | Checked by | Owner if it fails |
|---|---|---|---|
| Search quality | recall@5 within 0.02 of the SAGE baseline | bench_128 | C |
| Abstention | out-of-scope false accepts ≤ baseline + 1 | bench_128 | C |
| Dedup | ≥ 29/30 reworded duplicates caught; 6/6 non-SAP rejected | writeback bench | C |
| Moderation reaches agents | 0 hidden, deleted or private-category KUs returned, from the very next search | acceptance suite | B |
| Agent tools unchanged | 0 differences from contracts/mcp-tools.json; Joule and Claude Code work unmodified | contract test, manual check | B |
| Data complete | import and KU counts match the sources; 0 KUs without a post | A5 checks | A |
| Speed | p50 search < 5 s, p95 < 9 s at 10 parallel users | C9 probe | C (judge), A (infra) |
| Core untouched | 0 changed files outside owned folders | CI guard | A |

If a gate fails, its owner gets two days to fix it. If search quality still fails after that, agents keep using today's SAGE for that ring while people move to Discourse, and C tunes the search. Every other gate blocks the rollout.

## 11. Risks

| Risk | Likelihood | Effect | Response |
|---|---|---|---|
| Search on posts is weaker than today's search on KUs | Medium | Agents get worse answers | Keep distilled KU fields on posts and search those, not raw posts; the gate catches it; the fallback is in section 10 |
| AI Core credentials are only on one laptop | High | C, and B's real tests, are blocked | Put them in a shared secret store by 2 Dec; until then use the C1 mock |
| Discourse MCP OAuth does not work with IAS | Medium | Agents can't log in | B checks it in week 1 (B1); fallback is the Python connector on /sage/api/v1/ with user API keys |
| Stack Overflow users don't all map to IAS | Medium | Posts attributed to placeholder users | A4 imports unmatched users as staged users that merge on first IAS login |
| Holidays (24 Dec – 1 Jan) | Certain | A week lost | Build ends 18 Dec, with a buffer to 23 Dec |
| Discourse upgrades break the plugin | Low | A release is held back | Pin a release tag; A rebases monthly; B's specs run in CI on every bump |
| GPL scope of the plugin | Low | Legal delay | SAP logic stays in the Python service and the plugin stays thin; share the layout with the open source office in week 1 |
