# Demo load: 50 answered + 10 unanswered SO Q&A into sage-dev Discourse

A read-only extract from live SAGE (sapq) → transform → load into the `sage-dev`
Discourse, proving the KU extension tables work with real, richly-attributed data.
This is a DEMO migration (60 questions), not the full one.

## Pipeline
1. `extract_test_5010.py` — read-only SELECTs from SAGE `sapq/postgres-0` (authorized,
   no email). Pulls 50 answered + 10 unanswered questions, their answer-KUs (with
   vector + score + confidence + is_accepted), and all authors (askers ∪ answerers)
   keyed by **user_id** (NOT display_name — names mismatch ~12%) with reputation + badges.
   Out: `$OUT/bundle.json`.
      NS_SAGE=sapq PG_POD=postgres-0 OUT=/tmp/sage_test_extract python3 -I extract_test_5010.py
2. `load_test_5010.rb` — rails runner in the sage-dev discourse pod. question→topic,
   answer-KU→reply post (attributed to real author by id), accepted→discourse-solved,
   + sage_knowledge_units + sage_ku_embeddings rows, + user custom fields
   (so_reputation / so_user_type / so_*_count / so_badges). Evidence defaults where absent.
      kubectl -n sage-dev cp bundle.json <pod>:/tmp/test_bundle.json -c discourse
      kubectl -n sage-dev exec -i <pod> -c discourse -- env SAGE_TEST_BUNDLE=/tmp/test_bundle.json bin/rails runner - < load_test_5010.rb

## Verified working (2026-12-02)
60 topics, 81 answer-posts (all with 384-dim vectors), 113 users w/ reputation+badges,
24 accepted→solved, HNSW cosine search live. Real author attribution (no admin fallback).
No email pulled.

## Known display gaps (data IS stored; needs the plugin to render)
- so_score (upvotes), confidence, tier: stored in sage_knowledge_units, not yet displayed.
- images render as raw URLs (so:body_markdown keeps bare img links) — transform fix pending.
- reputation/badges: in user custom fields, need profile/plugin rendering.

## Prereqs
- contracts/schema.sql applied to the sage-dev DB (the 6 sage_* tables).
- pgvector extension (present on sage-dev).
- bge-small embedder (vectors are COPIED from SAGE, not recomputed, for this demo).
