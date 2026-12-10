# frozen_string_literal: true

RSpec.describe DiscourseSageReputation::ReputationEvent do
  it { is_expected.to belong_to(:user) }
  it { is_expected.to belong_to(:tag) }

  it { is_expected.to validate_presence_of(:user_id) }
  it { is_expected.to validate_presence_of(:tag_id) }
  it { is_expected.to validate_presence_of(:points) }
  it { is_expected.to validate_presence_of(:source_type) }
  it { is_expected.to validate_presence_of(:source_id) }

  it { is_expected.to validate_inclusion_of(:reason).in_array(described_class::REASONS) }

  describe "scopes" do
    fab!(:tag)
    fab!(:other_tag, :tag)
    fab!(:user)
    fab!(:other_user, :user)
    fab!(:event) { Fabricate(:sage_reputation_event, user:, tag:) }

    before do
      Fabricate(:sage_reputation_event, user: other_user, tag:)
      Fabricate(:sage_reputation_event, user:, tag: other_tag)
    end

    it "filters by user" do
      expect(described_class.for_user(user)).to contain_exactly(
        event,
        described_class.find_by(user:, tag: other_tag),
      )
    end

    it "filters by tag" do
      expect(described_class.for_tag(tag).pluck(:user_id)).to contain_exactly(user.id, other_user.id)
    end
  end
end
