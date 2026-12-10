# frozen_string_literal: true

module ::DiscourseSage
  # Item 4 — usage-event logging + the agent-vs-human acceptance analytics.
  #
  # Data source: the append-only `sage_ku_events` table (model: DiscourseSage::KuEvent).
  # Analytics are DERIVED by aggregating over that table at read time — there is no
  # stored summary table.
  #
  # ── Event vocabularies ──────────────────────────────────────────────────────
  # The `sage_ku_events.event` column has a DB CHECK constraint:
  #   event IN ('proposed','approved','confirmed','flagged','superseded','hidden','restored')
  # Those are KU *lifecycle* transitions.
  #
  # The agent-usage family (retrieval / accepted / applied / rejected) describes an
  # agent *consuming* a KU and is NOT in that CHECK list. Rather than alter a table we
  # don't own (a schema change) we keep the lifecycle column clean and record the
  # usage kind inside the `data` jsonb under the "usage" key, logged against a valid
  # lifecycle event ('confirmed'). `summary` reads the usage kind back out of `data`.
  # See LIFECYCLE_EVENTS / USAGE_EVENTS below.
  module Analytics
    # Valid values for the CHECK-constrained `event` column.
    LIFECYCLE_EVENTS = %w[proposed approved confirmed flagged superseded hidden restored].freeze

    # Agent-usage kinds. These are stored in data->>'usage', NOT in the event column.
    USAGE_EVENTS = %w[retrieval accepted applied rejected].freeze

    # When an agent-usage event is logged we persist it against this lifecycle value
    # so the CHECK constraint is satisfied; the real kind lives in data["usage"].
    USAGE_LIFECYCLE_PROXY = "confirmed"

    # Heuristic for classifying the actor that produced an event.
    # An actor is treated as an AGENT when its username ends in "_agent" (the
    # "<user>_agent" convention used across the SAGE/CQ stack) OR the account is a
    # Discourse bot/system account (negative user id — Discourse reserves ids < 0 for
    # system/bot users). Everyone else (and a nil/unknown actor) counts as human.
    AGENT_USERNAME_RE = /_agent\z/i

    module_function

    # ── 1. Event logging helper ────────────────────────────────────────────────
    # Inserts one row into sage_ku_events.
    #
    # `event` may be a lifecycle event (proposed/approved/.../restored) OR a usage
    # event (retrieval/accepted/applied/rejected). Usage events are stored under a
    # lifecycle proxy with the real kind in data["usage"] so the CHECK constraint holds.
    #
    # Returns the created DiscourseSage::KuEvent.
    def log(
      ku_id:,
      event:,
      actor_user_id: nil,
      from_status: nil,
      to_status: nil,
      from_tier: nil,
      to_tier: nil,
      confidence_before: nil,
      confidence_after: nil,
      reason: nil,
      data: {}
    )
      event = event.to_s
      data = (data || {}).dup

      stored_event =
        if USAGE_EVENTS.include?(event)
          data["usage"] = event
          USAGE_LIFECYCLE_PROXY
        elsif LIFECYCLE_EVENTS.include?(event)
          event
        else
          # Unknown kind: do NOT silently write a value the CHECK constraint rejects.
          raise ArgumentError,
                "DiscourseSage::Analytics.log: unknown event #{event.inspect}; " \
                  "expected one of #{(LIFECYCLE_EVENTS + USAGE_EVENTS).inspect}"
        end

      KuEvent.create!(
        ku_id: ku_id,
        event: stored_event,
        actor_user_id: actor_user_id,
        from_status: from_status,
        to_status: to_status,
        from_tier: from_tier,
        to_tier: to_tier,
        confidence_before: confidence_before,
        confidence_after: confidence_after,
        reason: reason,
        data: data,
      )
    end

    # ── 2. Analytics aggregation ────────────────────────────────────────────────
    # Aggregate over sage_ku_events within the window and split every usage event by
    # agent vs human actor. Returns:
    #
    #   {
    #     window_days: Integer,
    #     agent:  { retrieval:, accepted:, applied:, rejected: },
    #     human:  { retrieval:, accepted:, applied:, rejected: },
    #     lifecycle: { proposed:, approved:, confirmed:, flagged:, superseded:, hidden:, restored: },
    #     totals: { agent:, human:, usage_events:, lifecycle_events:, all_events: },
    #   }
    #
    # "agents are giving right answers" = agent.accepted / agent.retrieval etc.
    def summary(window_days: 30)
      window_days = window_days.to_i
      since = window_days.positive? ? window_days.days.ago : nil

      scope = KuEvent.all
      scope = scope.where("sage_ku_events.created_at >= ?", since) if since

      # Resolve agent actors once: usernames ending in _agent, plus bot/system (id<0).
      agent_user_ids = agent_actor_ids

      agent_bucket = usage_zero
      human_bucket = usage_zero
      lifecycle = lifecycle_zero

      # jsonb ->> is text; usage key only present on usage events.
      rows =
        scope.pluck(
          Arel.sql("event"),
          Arel.sql("actor_user_id"),
          Arel.sql("data ->> 'usage'"),
        )

      rows.each do |event, actor_user_id, usage|
        if usage.present? && USAGE_EVENTS.include?(usage)
          bucket = agent?(actor_user_id, agent_user_ids) ? agent_bucket : human_bucket
          bucket[usage.to_sym] += 1
        elsif LIFECYCLE_EVENTS.include?(event)
          lifecycle[event.to_sym] += 1
        end
      end

      agent_total = agent_bucket.values.sum
      human_total = human_bucket.values.sum
      lifecycle_total = lifecycle.values.sum

      {
        window_days: window_days,
        agent: agent_bucket,
        human: human_bucket,
        lifecycle: lifecycle,
        totals: {
          agent: agent_total,
          human: human_total,
          usage_events: agent_total + human_total,
          lifecycle_events: lifecycle_total,
          all_events: agent_total + human_total + lifecycle_total,
        },
      }
    end

    # ── helpers ─────────────────────────────────────────────────────────────────

    def usage_zero
      USAGE_EVENTS.each_with_object({}) { |k, h| h[k.to_sym] = 0 }
    end

    def lifecycle_zero
      LIFECYCLE_EVENTS.each_with_object({}) { |k, h| h[k.to_sym] = 0 }
    end

    # Set of user ids considered agents: username matches /_agent$/ OR bot/system (id<0).
    def agent_actor_ids
      ids = ::User.where("username ~* ?", "_agent$").pluck(:id)
      ids.concat(::User.where("id < 0").pluck(:id))
      ids.uniq.to_set
    end

    # An event's actor is an agent when its id is in the resolved agent set.
    # A nil actor (system-less usage with no attributed user) counts as human.
    def agent?(actor_user_id, agent_user_ids)
      return false if actor_user_id.nil?
      agent_user_ids.include?(actor_user_id)
    end
  end
end
