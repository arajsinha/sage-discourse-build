-- SAGE Knowledge Unit schema — contract C2 / B.
-- BASE: Roshan's 6-table design (sage_knowledge_units, _embeddings, _versions,
-- _events, _confirmations, _flags). A-grade pass applied on top of his structure:
--   * `tier` split into scope_tier (cq storage) + trust_tier (evidence rollup) — the
--     two were conflated; cq Tier = local|private|public, evidence tier = tested|
--     applied|reasoned. They are different concepts (verified against cq/models.py +
--     models/evidence.py), so two columns.
--   * CHECK constraints enforced for the ranges/enums Roshan documented as comments.
--   * so_id typed bigint (SO ids are integers everywhere else).
--   * ON DELETE rules defined (keep the KU record if a post is deleted → SET NULL).
-- Nothing structural of Roshan's design changed.
--
-- FULLY ADDITIVE: 6 NEW sage_* tables. They only REFERENCE Discourse's native
-- posts/topics/users via FK (a FK reads a native id; it never alters the native
-- table). No column added to any core table, no core table altered. Pristine-safe.
-- B registers these as Discourse plugin migrations (this .sql is the source of truth).

CREATE EXTENSION IF NOT EXISTS vector;

-- ─────────────────────────────────────────────────────────────────────────────
-- 1. sage_knowledge_units — one row per KU, linked to a Discourse post.
CREATE TABLE IF NOT EXISTS sage_knowledge_units (
    id                   bigserial PRIMARY KEY,
    ku_id                text UNIQUE,   -- original SAGE id (ku_<hex>); query/join key, null for Discourse-native KUs
    kind                 varchar NOT NULL DEFAULT 'solution'
                           CHECK (kind IN ('solution','article','answer')),  -- gc_sage_kind -> the "Type" shown in UI
    post_id              bigint REFERENCES posts(id)  ON DELETE SET NULL,  -- null while pending review
    topic_id             bigint REFERENCES topics(id) ON DELETE SET NULL,
    created_by_user_id   bigint REFERENCES users(id)  ON DELETE SET NULL,

    status     varchar NOT NULL DEFAULT 'pending'
                 CHECK (status IN ('pending','active','stale','superseded','rejected','retired')),
    -- two distinct tiers (see header): storage scope vs evidence-maturity rollup
    scope_tier varchar NOT NULL DEFAULT 'local'
                 CHECK (scope_tier IN ('local','private','public')),
    trust_tier varchar NOT NULL DEFAULT 'unverified'
                 CHECK (trust_tier IN ('unverified','reasoned','applied','tested')),

    confidence    double precision NOT NULL DEFAULT 0.5
                    CHECK (confidence >= 0.0 AND confidence <= 1.0),
    confirmations integer NOT NULL DEFAULT 0,

    summary    varchar(500) NOT NULL,
    detail     text NOT NULL,
    action     text NOT NULL,
    domains    varchar[] NOT NULL DEFAULT '{}',
    languages  varchar[] NOT NULL DEFAULT '{}',
    frameworks varchar[] NOT NULL DEFAULT '{}',
    pattern    varchar NOT NULL DEFAULT '',

    superseded_by_id bigint REFERENCES sage_knowledge_units(id) ON DELETE SET NULL,
    supersedes_id    bigint REFERENCES sage_knowledge_units(id) ON DELETE SET NULL,

    evidence_list    jsonb NOT NULL DEFAULT '[]',  -- [{tier,text,env,by,at}]
    last_evidence_at timestamptz,                  -- for decay

    so_id       bigint,       -- Stack Overflow source id (integer everywhere else)
    so_score    integer,      -- SO net upvotes
    so_accepted boolean NOT NULL DEFAULT false,    -- SO accepted-answer flag
    so_views    integer,      -- SO view count

    last_confirmed_at timestamptz,
    last_decay_at     timestamptz,
    created_at        timestamptz NOT NULL DEFAULT now(),
    updated_at        timestamptz NOT NULL DEFAULT now(),
    UNIQUE (post_id)   -- one KU per answer post (idempotent load target)
);
CREATE INDEX IF NOT EXISTS idx_sku_post   ON sage_knowledge_units (post_id);
CREATE INDEX IF NOT EXISTS idx_sku_topic  ON sage_knowledge_units (topic_id);
CREATE INDEX IF NOT EXISTS idx_sku_status ON sage_knowledge_units (status);
CREATE INDEX IF NOT EXISTS idx_sku_so     ON sage_knowledge_units (so_id);

-- ─────────────────────────────────────────────────────────────────────────────
-- 2. sage_ku_embeddings — full-precision vector index for agent search.
-- SEPARATE from Discourse AI's binary-quantized index (that stays untouched).
CREATE TABLE IF NOT EXISTS sage_ku_embeddings (
    ku_id     bigint PRIMARY KEY REFERENCES sage_knowledge_units(id) ON DELETE CASCADE,
    embedding vector(384) NOT NULL       -- bge-small-en-v1.5
);
CREATE INDEX IF NOT EXISTS idx_sku_embedding_hnsw
    ON sage_ku_embeddings USING hnsw (embedding vector_cosine_ops);

-- ─────────────────────────────────────────────────────────────────────────────
-- 3. sage_ku_versions — immutable edit history, one row per version per KU.
CREATE TABLE IF NOT EXISTS sage_ku_versions (
    id                 bigserial PRIMARY KEY,
    ku_id              bigint NOT NULL REFERENCES sage_knowledge_units(id) ON DELETE CASCADE,
    version            integer NOT NULL,
    summary            varchar(500),
    detail             text,
    action             text,
    domains            varchar[],
    languages          varchar[],
    frameworks         varchar[],
    summary_hash       varchar,
    detail_hash        varchar,
    action_hash        varchar,
    edit_type          varchar CHECK (edit_type IS NULL OR edit_type IN ('cosmetic','substantive')),  -- from /edits/classify
    created_by_user_id bigint REFERENCES users(id) ON DELETE SET NULL,
    created_at         timestamptz NOT NULL DEFAULT now(),
    UNIQUE (ku_id, version)
);
CREATE INDEX IF NOT EXISTS idx_skv_ku ON sage_ku_versions (ku_id);

-- ─────────────────────────────────────────────────────────────────────────────
-- 4. sage_ku_events — append-only audit log. Every status/confidence change.
CREATE TABLE IF NOT EXISTS sage_ku_events (
    id                bigserial PRIMARY KEY,
    ku_id             bigint NOT NULL REFERENCES sage_knowledge_units(id) ON DELETE CASCADE,
    event             varchar NOT NULL
                        CHECK (event IN ('proposed','approved','confirmed','flagged',
                                         'superseded','hidden','restored')),
    from_status       varchar,
    to_status         varchar,
    from_tier         varchar,
    to_tier           varchar,
    confidence_before double precision,
    confidence_after  double precision,
    actor_user_id     bigint REFERENCES users(id) ON DELETE SET NULL,
    reason            text,
    data              jsonb NOT NULL DEFAULT '{}',
    created_at        timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_ske_ku ON sage_ku_events (ku_id, created_at);

-- ─────────────────────────────────────────────────────────────────────────────
-- 5. sage_confirmations — one row per user per KU (prevents double-counting).
CREATE TABLE IF NOT EXISTS sage_confirmations (
    id         bigserial PRIMARY KEY,
    ku_id      bigint NOT NULL REFERENCES sage_knowledge_units(id) ON DELETE CASCADE,
    user_id    bigint REFERENCES users(id) ON DELETE SET NULL,
    source     varchar NOT NULL DEFAULT 'api' CHECK (source IN ('api','accept')),
    counted    boolean NOT NULL DEFAULT true,  -- true = moved confidence (first confirm by this user)
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (ku_id, user_id)
);

-- ─────────────────────────────────────────────────────────────────────────────
-- 6. sage_flags — one row per user per KU (incorrect/stale/duplicate reports).
CREATE TABLE IF NOT EXISTS sage_flags (
    id                  bigserial PRIMARY KEY,
    ku_id               bigint NOT NULL REFERENCES sage_knowledge_units(id) ON DELETE CASCADE,
    user_id             bigint REFERENCES users(id) ON DELETE SET NULL,
    reason              varchar NOT NULL CHECK (reason IN ('incorrect','stale','duplicate')),
    detail              text,
    duplicate_of_ku_id  bigint REFERENCES sage_knowledge_units(id) ON DELETE SET NULL,
    created_at          timestamptz NOT NULL DEFAULT now(),
    UNIQUE (ku_id, user_id)
);
