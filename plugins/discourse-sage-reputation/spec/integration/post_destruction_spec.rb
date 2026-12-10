# frozen_string_literal: true

RSpec.describe DiscourseSageReputation::Listeners do
  fab!(:tag)
  fab!(:author, :user)
  fab!(:topic)
  fab!(:post) { Fabricate(:post, topic:, user: author) }

  before do
    SiteSetting.sage_reputation_enabled = true
    SiteSetting.tagging_enabled = true
    DiscourseTagging.tag_topic_by_names(topic, Discourse.system_user.guardian, [tag.name])
  end

  def seed_points(reason: "vote_up", source_type: "PostVotingVote", source_id: 1, points: 10)
    DiscourseSageReputation::RecordEvent.call(
      params: {
        recipient_id: author.id,
        post_id: post.id,
        reason:,
        points:,
        source_type:,
        source_id:,
      },
      options: {
      },
    )
  end

  describe "self-credit" do
    it "ignores a reaction from the post's own author" do
      expect { DiscourseSageReputation::Listeners.on_reaction(post, author) }.not_to change {
        DiscourseSageReputation::ReputationEvent.where(user_id: author.id).count
      }
    end
  end

  describe "post destruction" do
    before { seed_points(reason: "accepted", source_type: "accepted_solution", source_id: post.id) }

    it "removes the post's reputation events when the post is destroyed" do
      expect(DiscourseSageReputation::ReputationEvent.where(post_id: post.id).count).to be_positive

      expect { PostDestroyer.new(Discourse.system_user, post, context: "spec").destroy }.to change {
        DiscourseSageReputation::ReputationEvent.where(post_id: post.id).count
      }.to(0)
    end

    it "drops the author's tag score back to zero after destruction" do
      PostDestroyer.new(Discourse.system_user, post, context: "spec").destroy
      score = DiscourseSageReputation::ReputationScore.find_by(user: author, tag:)&.score.to_i
      expect(score).to eq(0)
    end
  end
end
