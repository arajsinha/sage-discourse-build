# frozen_string_literal: true

RSpec.describe DiscourseSage::Analytics do
  # Agent actors: one by the /_agent$/ username convention, one a bot (id < 0).
  fab!(:agent_user) { Fabricate(:user, username: "roshan_agent") }
  fab!(:bot_user) { Fabricate(:user, id: -42, username: "sage_bot") }
  # Human actors.
  fab!(:human_user) { Fabricate(:user, username: "aryan") }
  fab!(:human_user_2) { Fabricate(:user, username: "abhishek") }

  def log(event, actor, **opts)
    described_class.log(ku_id: 1, event: event, actor_user_id: actor&.id, **opts)
  end

  describe ".log" do
    it "stores lifecycle events verbatim in the event column" do
      ev = log("approved", human_user)
      expect(ev.event).to eq("approved")
      expect(ev.data["usage"]).to be_nil
    end

    it "maps agent-usage kinds into data->usage under the 'confirmed' lifecycle proxy" do
      ev = log("retrieval", agent_user)
      expect(ev.event).to eq(DiscourseSage::Analytics::USAGE_LIFECYCLE_PROXY)
      expect(ev.event).to eq("confirmed")
      expect(ev.data["usage"]).to eq("retrieval")
    end

    it "preserves caller-supplied data when mapping a usage event" do
      ev = log("accepted", agent_user, data: { "topic" => "cap" })
      expect(ev.data["usage"]).to eq("accepted")
      expect(ev.data["topic"]).to eq("cap")
    end

    it "raises on an unknown event instead of writing a CHECK-violating row" do
      expect { log("teleported", human_user) }.to raise_error(ArgumentError)
    end
  end

  describe ".summary" do
    before do
      # Agent usage: retrieval x3, accepted x2, applied x1, rejected x1
      3.times { log("retrieval", agent_user) }
      2.times { log("accepted", agent_user) }
      log("applied", bot_user)      # bot counts as agent
      log("rejected", agent_user)

      # Human usage: retrieval x1, accepted x1
      log("retrieval", human_user)
      log("accepted", human_user_2)

      # Lifecycle events (not usage) — counted separately, not in agent/human buckets.
      log("approved", human_user)
      log("confirmed", agent_user) # a real lifecycle confirm, no data[usage]
      log("flagged", human_user_2)
    end

    it "splits usage events into agent vs human buckets" do
      s = described_class.summary(window_days: 30)

      expect(s[:agent]).to eq(retrieval: 3, accepted: 2, applied: 1, rejected: 1)
      expect(s[:human]).to eq(retrieval: 1, accepted: 1, applied: 0, rejected: 0)
    end

    it "counts lifecycle events separately from usage" do
      s = described_class.summary(window_days: 30)

      # 'confirmed' includes the 7 usage proxies (3+2+1+1 agent + 1+1 human = 9)
      # PLUS the one genuine lifecycle confirm = 10. Usage proxies carry data[usage]
      # so they are excluded from the lifecycle bucket; only the genuine confirm counts.
      expect(s[:lifecycle][:confirmed]).to eq(1)
      expect(s[:lifecycle][:approved]).to eq(1)
      expect(s[:lifecycle][:flagged]).to eq(1)
    end

    it "reports totals" do
      s = described_class.summary(window_days: 30)

      expect(s[:totals][:agent]).to eq(7)
      expect(s[:totals][:human]).to eq(2)
      expect(s[:totals][:usage_events]).to eq(9)
      expect(s[:totals][:lifecycle_events]).to eq(3)
      expect(s[:totals][:all_events]).to eq(12)
      expect(s[:window_days]).to eq(30)
    end

    it "honours the window_days filter" do
      old = log("retrieval", agent_user)
      old.update!(created_at: 90.days.ago)

      recent = described_class.summary(window_days: 30)
      wide = described_class.summary(window_days: 365)

      expect(wide[:agent][:retrieval]).to eq(recent[:agent][:retrieval] + 1)
    end

    it "treats a nil actor as human" do
      log("retrieval", nil)
      s = described_class.summary(window_days: 30)
      expect(s[:human][:retrieval]).to eq(2) # 1 from before + this nil-actor one
    end
  end
end
