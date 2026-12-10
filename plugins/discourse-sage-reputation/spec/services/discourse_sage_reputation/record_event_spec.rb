# frozen_string_literal: true

RSpec.describe DiscourseSageReputation::RecordEvent do
  describe described_class::Contract, type: :model do
    it { is_expected.to validate_presence_of(:recipient_id) }
    it { is_expected.to validate_presence_of(:post_id) }
    it { is_expected.to validate_presence_of(:source_type) }
    it { is_expected.to validate_presence_of(:source_id) }
    it { is_expected.to validate_inclusion_of(:reason).in_array(%w[vote_up vote_down accepted reaction]) }
  end

  describe ".call" do
    subject(:result) { described_class.call(params:, options:) }

    fab!(:tag)
    fab!(:other_tag, :tag)
    fab!(:author, :user)
    fab!(:topic)
    fab!(:post) { Fabricate(:post, topic:, user: author) }

    let(:params) do
      {
        recipient_id: author.id,
        post_id: post.id,
        reason: "vote_up",
        points: 10,
        source_type: "PostVotingVote",
        source_id: 42,
      }
    end
    let(:options) { {} }

    before do
      SiteSetting.tagging_enabled = true
      SiteSetting.sage_sme_threshold = 100
      DiscourseTagging.tag_topic_by_names(topic, Discourse.system_user.guardian, [tag.name, other_tag.name])
    end

    context "when the contract is invalid" do
      let(:params) { super().merge(reason: "bogus") }

      it { is_expected.to fail_a_contract }
    end

    context "when the post is not found" do
      let(:params) { super().merge(post_id: -1) }

      it { is_expected.to fail_to_find_a_model(:post) }
    end

    context "when the topic has no tags" do
      before { topic.tags.clear }

      it { is_expected.to fail_to_find_a_model(:tags) }
    end

    context "when the daily cap is exceeded" do
      before do
        SiteSetting.sage_rep_daily_cap = 5
        Fabricate(
          :sage_reputation_event,
          user: author,
          tag:,
          points: 10,
          reason: "vote_up",
          source_type: "x",
          source_id: 1,
        )
      end

      it { is_expected.to fail_a_policy(:under_daily_cap) }
    end

    context "when the daily vote cap is reached but the signal is an accepted answer" do
      let(:params) do
        super().merge(reason: "accepted", source_type: "accepted_solution", source_id: post.id)
      end

      before do
        SiteSetting.sage_rep_daily_cap = 5
        Fabricate(
          :sage_reputation_event,
          user: author,
          tag:,
          points: 10,
          reason: "vote_up",
          source_type: "x",
          source_id: 1,
        )
      end

      it "is exempt from the cap (accepts, like bounties, don't count toward it)" do
        expect(result).to run_successfully
      end
    end

    context "when recording a new signal" do
      it { is_expected.to run_successfully }

      it "writes one ledger row per tag" do
        expect { result }.to change { DiscourseSageReputation::ReputationEvent.count }.by(2)
      end

      it "builds a rollup score per tag" do
        result
        expect(DiscourseSageReputation::ReputationScore.find_by(user: author, tag:).score).to eq(10)
        expect(DiscourseSageReputation::ReputationScore.find_by(user: author, tag: other_tag).score).to eq(
          10,
        )
      end

      it "is idempotent on replay" do
        described_class.call(params:, options:)
        expect { result }.not_to change { DiscourseSageReputation::ReputationEvent.count }
      end
    end

    context "when removing a previously recorded signal" do
      let(:options) { { remove: true } }

      before { described_class.call(params:, options: {}) }

      it { is_expected.to run_successfully }

      it "deletes the ledger rows" do
        expect { result }.to change { DiscourseSageReputation::ReputationEvent.count }.by(-2)
      end

      it "drops the rollup score back to zero" do
        result
        expect(DiscourseSageReputation::ReputationScore.find_by(user: author, tag:).score).to eq(0)
      end
    end

    context "when the score crosses the SME threshold" do
      let(:params) { super().merge(points: 150) }

      it "auto-grants expertise for each tag" do
        result
        expect(DiscourseSageReputation::Expertise.where(user: author, auto: true).pluck(:tag_id)).to contain_exactly(
          tag.id,
          other_tag.id,
        )
      end
    end
  end
end
