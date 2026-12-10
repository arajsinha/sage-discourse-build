# frozen_string_literal: true

# Item 2 — unit tests for the KU knowledge-panel assembly and the profile serializer
# field exposure. The mechanisms service is STUBBED (never hits a live service), and
# the KU / embedding / topic lookups are stubbed too, so this spec needs no
# sage_knowledge_units table and runs as pure assembly-logic tests.

describe DiscourseSage::KnowledgePanel do
  # A minimal KU stand-in — only the methods for_ku touches. Avoids needing the
  # sage_knowledge_units table (created by an external contract, not a plugin migration).
  def build_ku(
    ku_id: "ku_1",
    kind: "answer",
    confidence: 0.4,
    trust_tier: "tested",
    so_score: 12,
    so_accepted: true
  )
    ku = Object.new
    ku.define_singleton_method(:nil?) { false }
    ku.define_singleton_method(:ku_id) { ku_id }
    ku.define_singleton_method(:confidence) { confidence }
    { kind: kind, trust_tier: trust_tier, so_score: so_score, so_accepted: so_accepted }.each do |m, v|
      ku.define_singleton_method(m) { v }
    end
    # `try` is used in the production code for the soft-optional columns.
    ku.define_singleton_method(:try) { |m, *| respond_to?(m) ? public_send(m) : nil }
    ku
  end

  before do
    # Never resolve real neighbours in these unit tests.
    allow(DiscourseSage::KuEmbedding).to receive(:related).and_return([])
  end

  describe ".for_ku" do
    it "returns nil for a nil KU" do
      expect(described_class.for_ku(nil)).to be_nil
    end

    it "uses the mechanism's effective confidence / freshness / contested / verifiers when present" do
      allow(DiscourseSage::MechanismsClient).to receive(:confidence).and_return(
        {
          "effective" => 0.82,
          "freshness" => "fresh",
          "contested" => true,
          "verification" => { "distinct_submitters" => 3 },
        },
      )

      panel = described_class.for_ku(build_ku(confidence: 0.4))

      expect(panel[:effective_confidence]).to eq(0.82)
      expect(panel[:confidence]).to eq(0.4) # stored scalar is still surfaced
      expect(panel[:freshness]).to eq("fresh")
      expect(panel[:contested]).to eq(true)
      expect(panel[:verifiers]).to eq(3)
      expect(panel[:type]).to eq("answer")
      expect(panel[:tier]).to eq("tested")
      expect(panel[:so_score]).to eq(12)
      expect(panel[:so_accepted]).to eq(true)
    end

    it "falls back to the stored confidence when the mechanism returns nil (fail-soft)" do
      allow(DiscourseSage::MechanismsClient).to receive(:confidence).and_return(nil)

      panel = described_class.for_ku(build_ku(confidence: 0.4))

      expect(panel[:effective_confidence]).to eq(0.4)
      expect(panel[:freshness]).to be_nil
      expect(panel[:contested]).to eq(false)
      expect(panel[:verifiers]).to be_nil
    end

    it "accepts alternate verifier key names from the mechanism" do
      allow(DiscourseSage::MechanismsClient).to receive(:confidence).and_return(
        { "effective" => 0.5, "verification" => { "verifiers" => 2 } },
      )
      panel = described_class.for_ku(build_ku)
      expect(panel[:verifiers]).to eq(2)
    end

    it "does not raise when the mechanism call itself throws (fail-soft)" do
      allow(DiscourseSage::MechanismsClient).to receive(:confidence).and_raise(StandardError.new("boom"))
      panel = described_class.for_ku(build_ku(confidence: 0.33))
      expect(panel[:effective_confidence]).to eq(0.33)
    end
  end

  describe ".related_topics" do
    before { allow(DiscourseSage::MechanismsClient).to receive(:confidence).and_return(nil) }

    it "maps nearest-neighbour ku_ids back to their topics, nearest-first" do
      allow(DiscourseSage::KuEmbedding).to receive(:related).with("ku_1", limit: 5).and_return(
        [["ku_2", 0.1], ["ku_3", 0.2]],
      )

      topic2 = instance_double("Topic", id: 20, title: "Second topic")
      topic3 = instance_double("Topic", id: 30, title: "Third topic")
      neighbour2 = double("KU2", ku_id: "ku_2", topic: topic2)
      neighbour3 = double("KU3", ku_id: "ku_3", topic: topic3)

      relation = double("relation")
      allow(DiscourseSage::KnowledgeUnit).to receive(:where).with(ku_id: %w[ku_2 ku_3]).and_return(relation)
      allow(relation).to receive(:includes).with(:topic).and_return([neighbour2, neighbour3])

      related = described_class.related_topics(build_ku(ku_id: "ku_1"))

      expect(related).to eq(
        [{ topic_id: 20, title: "Second topic" }, { topic_id: 30, title: "Third topic" }],
      )
    end

    it "returns [] when there are no neighbours" do
      allow(DiscourseSage::KuEmbedding).to receive(:related).and_return([])
      expect(described_class.related_topics(build_ku)).to eq([])
    end

    it "skips neighbours whose KU or topic is missing" do
      allow(DiscourseSage::KuEmbedding).to receive(:related).and_return([["ku_2", 0.1], ["ku_gone", 0.2]])
      topic2 = instance_double("Topic", id: 20, title: "Second topic")
      neighbour2 = double("KU2", ku_id: "ku_2", topic: topic2)
      relation = double("relation")
      allow(DiscourseSage::KnowledgeUnit).to receive(:where).and_return(relation)
      # only ku_2 resolves; ku_gone has no row
      allow(relation).to receive(:includes).with(:topic).and_return([neighbour2])

      expect(described_class.related_topics(build_ku)).to eq([{ topic_id: 20, title: "Second topic" }])
    end

    it "returns [] (not raise) when the DB lookup throws" do
      allow(DiscourseSage::KuEmbedding).to receive(:related).and_raise(StandardError.new("db down"))
      expect(described_class.related_topics(build_ku)).to eq([])
    end
  end

  describe ".independent_verifiers" do
    it "is nil when verification is absent" do
      expect(described_class.independent_verifiers(nil)).to be_nil
    end

    it "reads a bare integer" do
      expect(described_class.independent_verifiers(4)).to eq(4)
    end

    it "prefers distinct_submitters over other keys" do
      expect(
        described_class.independent_verifiers("distinct_submitters" => 5, "total" => 9),
      ).to eq(5)
    end
  end

  describe "profile serializer" do
    # The custom fields are whitelisted in plugin.rb; here we assert the user
    # serializer exposes them as `sage_profile` once the plugin registers them.
    fab!(:user) do
      u = Fabricate(:user)
      u.custom_fields["so_reputation"] = "4210"
      u.custom_fields["so_user_type"] = "registered"
      u.custom_fields["so_badge_count"] = "17"
      u.custom_fields["so_badges"] = "gold:2,silver:5,bronze:10"
      u.custom_fields["so_top_tags"] = "abap,cap,fiori"
      u.custom_fields["so_answer_count"] = "88"
      u.custom_fields["so_question_count"] = "12"
      u.custom_fields["so_up_vote_count"] = "300"
      u.save_custom_fields
      u
    end

    before { SiteSetting.sage_enabled = true }

    it "exposes the SO reputation/badges/top-tags custom fields via sage_profile" do
      json = UserSerializer.new(user, scope: Guardian.new, root: false).as_json
      profile = json[:sage_profile]

      expect(profile).to be_present
      expect(profile[:reputation]).to eq("4210")
      expect(profile[:badges]).to eq("gold:2,silver:5,bronze:10")
      expect(profile[:top_tags]).to eq("abap,cap,fiori")
      expect(profile[:answer_count]).to eq("88")
      expect(profile[:up_vote_count]).to eq("300")
    end

    it "omits sage_profile for a user with no SO signals" do
      plain = Fabricate(:user)
      json = UserSerializer.new(plain, scope: Guardian.new, root: false).as_json
      expect(json[:sage_profile]).to be_nil
    end
  end
end
