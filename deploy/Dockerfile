# syntax=docker/dockerfile:1.7
# SAGE Discourse production image, layered so a normal code change only re-runs the
# last layer. Gems and JS packages are reused until their lockfiles change.
FROM discourse/base:release

# The base image ships its own Discourse checkout (main); wipe it so only our files exist.
RUN rm -rf /var/www/discourse \
 && install -d -m 0755 -o discourse -g discourse /var/www/discourse

WORKDIR /var/www/discourse
USER discourse
ENV RAILS_ENV=production

# Layer 1: Ruby gems — re-runs only when Gemfile / Gemfile.lock (or the path: gems) change.
# Gemfile has `gem ..., path: "migrations/<x>"` for 4 gems whose gemspecs Dir[]-glob their
# own lib/config/db at install time, so migrations/ must be present for `bundle install`.
COPY --chown=discourse:discourse Gemfile Gemfile.lock ./
COPY --chown=discourse:discourse migrations ./migrations
RUN bundle config set --local deployment true \
 && bundle config set --local without 'development test' \
 && bundle install --jobs 8 --retry 3

# Layer 2: our code + JS install + precompile. pnpm install runs here (not a separate
# `pnpm fetch` layer) because Discourse's pnpm-workspace.yaml declares workspace `packages:`
# and `patchedDependencies` (patches/), which fetch can't resolve from lockfiles alone.
# The pnpm store lives in a persistent BuildKit cache, so a code-only change re-installs
# fast from cache without re-downloading. SKIP_DB_AND_REDIS and the throwaway
# SECRET_KEY_BASE apply to this step only. .git (shallow) is needed by precompile.
COPY --chown=discourse:discourse . .
RUN --mount=type=cache,id=sage-pnpm-store,target=/home/discourse/.pnpm-store,uid=1000,gid=1000 \
    PNPM_HOME=/home/discourse/.local/share/pnpm \
    pnpm config set store-dir /home/discourse/.pnpm-store \
 && pnpm install --frozen-lockfile \
 && SKIP_DB_AND_REDIS=1 SECRET_KEY_BASE=build_time_only bin/rake assets:precompile \
 && rm -rf .git

# Pitchfork on :3000; UNICORN_SIDEKIQS (Deployment env) runs sidekiq in-process.
# DB, Redis, hostname and SECRET_KEY_BASE come from the Deployment env.
ENV UNICORN_BIND_ALL=1 \
    UNICORN_PORT=3000
EXPOSE 3000

CMD ["bin/pitchfork", "-E", "production", "-c", "config/pitchfork.conf.rb"]
