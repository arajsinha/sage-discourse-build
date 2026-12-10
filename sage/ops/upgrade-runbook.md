# SAGE Discourse — upgrade & build runbook

## Core is never patched
Discourse core stays byte-identical to a pinned upstream release tag. Upgrading =
move `sage/UPSTREAM` to a newer **release** tag (`vYYYY.MM.N`, NOT a `-latest`
rolling tag — those can catch mid-flight broken commits) and rebuild. Never edit
files outside the SAGE-owned folders.

## The base image carries its own Discourse checkout
`discourse/base:release` ships its own `/var/www/discourse` (tracking main).
`deploy/Dockerfile` MUST `rm -rf /var/www/discourse` before `COPY`, or COPY merges
our commit over newer base files and leaves extras behind.
**If a build complains about a file that isn't in our commit (e.g. a MISSING_EXPORT
for a component you can't find in `git ls-tree`), check this first** — it means the
wipe-before-COPY step is missing or the base changed.

## Build only from a clean clone of the exact commit
Never build from the working directory — untracked files (stray data dirs,
precompiled assets) leak into the context. Always:

```
rm -rf /tmp/sage-ctx
git clone --no-hardlinks <repo> /tmp/sage-ctx && cd /tmp/sage-ctx
git checkout <exact-sha>
docker buildx build --platform linux/amd64 --no-cache \
  -f deploy/Dockerfile -t <image>:<sha> --push .
```
(A clone, not `git archive` — precompile runs `git status`, so `.git` must exist;
the Dockerfile removes it after precompile.)

## Verify every image before deploy
`docker run --rm --entrypoint sh <image> -c 'cd /var/www/discourse; ls -a'` must
show: no `.git`, no `.env*`, no `discourse-spike`, no `contracts/fixtures/sample`.

## Sidekiq
This Discourse version supervises sidekiq inside the web process via
`UNICORN_SIDEKIQS` (see `config/pitchfork.conf.rb`). No separate sidekiq
deployment — set `UNICORN_SIDEKIQS=1` in the web env.

## Build-only env vars must NOT be image ENV
`SKIP_DB_AND_REDIS=1` and a placeholder `SECRET_KEY_BASE` are needed only during
`assets:precompile`. If set as image `ENV`, they persist at runtime:
`config/application.rb` then sets `GlobalSetting.skip_db`/`skip_redis`, so the app
ignores Postgres/Redis — the cache falls back to MemoryStore (crashes in
`after_fork`'s `Rails.cache.reconnect`) and site defaults are nil (`to_sym for nil`).
Put them inline on the precompile RUN line only:
`... && SKIP_DB_AND_REDIS=1 SECRET_KEY_BASE=build_time_only bin/rake assets:precompile`
The real SECRET_KEY_BASE comes from the Deployment's secret at runtime.

## A DB must only be migrated by the image built for its sage/UPSTREAM
Never run a migrate Job from an unverified image. If a DB is migrated by a newer
image (e.g. a bleeding-edge build), it gets schema/seed data the pinned release
can't handle — e.g. color_schemes with `base_scheme_id` outside the release's
known range crash every authenticated page (`to_sym for nil` in ColorScheme).
Fix: reset that namespace's DB (DROP/CREATE, re-create the `vector` extension),
re-migrate with ONLY the correct image, and FLUSHALL its Redis. Verify
`max(schema_migrations)` matches the release and no color_scheme has an unmapped
base_scheme_id. Only ever touch the dev namespace's DB — never sapq/postgres-0.

## The root .gitignore carries one SAGE block
The root `.gitignore` carries one SAGE block (un-ignores plugins/discourse-sage).
On upgrade, keep it at the end of the file; the guard allows only that exact block.
