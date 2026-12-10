# frozen_string_literal: true

RSpec.describe DiscourseSageReputation::ReputationScore do
  it { is_expected.to belong_to(:user) }
  it { is_expected.to belong_to(:tag) }

  it { is_expected.to validate_presence_of(:user_id) }
  it { is_expected.to validate_presence_of(:tag_id) }

  describe ".ranked" do
    fab!(:tag)

    it "orders by score descending" do
      low = Fabricate(:sage_reputation_score, tag:, score: 10)
      high = Fabricate(:sage_reputation_score, tag:, score: 90)
      mid = Fabricate(:sage_reputation_score, tag:, score: 50)

      expect(described_class.for_tag(tag).ranked).to eq([high, mid, low])
    end
  end
end
