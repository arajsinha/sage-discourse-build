# frozen_string_literal: true

RSpec.describe Jobs::SageRecomputeReputation do
  subject(:job) { described_class.new }

  fab!(:old_tag, :tag)
  fab!(:new_tag, :tag)
  fab!(:author, :user)
  fab!(:topic)
  fab!(:post) { Fabricate(:post, topic:, user: author) }

  before do
    SiteSetting.sage_reputation_enabled = true
    SiteSetting.tagging_enabled = true
    SiteSetting.sage_sme_threshold = 10
    DiscourseTagging.tag_topic_by_names(topic, Discourse.system_user.guardian, [old_tag.name])

    DiscourseSageReputation::RecordEvent.call(
      params: {
        recipient_id: author.id,
        post_id: post.id,
        reason: "accepted",
        points: 15,
        source_type: "accepted_solution",
        source_id: post.id,
      },
      options: {
      },
    )
  end

  it "grants SME on the original tag before any retag" do
    expect(
      DiscourseSageReputation::Expertise.where(user: author, tag: old_tag, auto: true),
    ).to exist
  end

  context "when the topic is retagged away from the scored tag" do
    before do
      DiscourseTagging.tag_topic_by_names(topic, Discourse.system_user.guardian, [new_tag.name])
    end

    it "drops the orphaned events, zeroes the old score, and revokes the auto-SME" do
      job.execute({})

      expect(DiscourseSageReputation::ReputationEvent.where(tag: old_tag)).not_to exist
      expect(
        DiscourseSageReputation::ReputationScore.find_by(user: author, tag: old_tag).score,
      ).to eq(0)
      expect(DiscourseSageReputation::Expertise.where(user: author, tag: old_tag)).not_to exist
    end

    it "leaves events on tags the topic still carries" do
      DiscourseSageReputation::RecordEvent.call(
        params: {
          recipient_id: author.id,
          post_id: post.id,
          reason: "reaction",
          points: 15,
          source_type: "post_reaction",
          source_id: post.id,
        },
        options: {
        },
      )

      job.execute({})

      expect(DiscourseSageReputation::ReputationEvent.where(tag: new_tag)).to exist
    end
  end
end
