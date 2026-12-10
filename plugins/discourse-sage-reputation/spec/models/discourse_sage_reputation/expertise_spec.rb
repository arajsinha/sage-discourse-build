# frozen_string_literal: true

RSpec.describe DiscourseSageReputation::Expertise do
  it { is_expected.to belong_to(:user) }
  it { is_expected.to belong_to(:tag) }
  it { is_expected.to belong_to(:granted_by).class_name("User").optional(true) }

  it { is_expected.to validate_presence_of(:user_id) }
  it { is_expected.to validate_presence_of(:tag_id) }

  describe "uniqueness" do
    fab!(:tag)
    fab!(:user)

    before { Fabricate(:sage_expertise, user:, tag:) }

    it "allows one record per user and tag" do
      expect(Fabricate.build(:sage_expertise, user:, tag:)).not_to be_valid
    end

    it "allows the same user on a different tag" do
      expect(Fabricate.build(:sage_expertise, user:, tag: Fabricate(:tag))).to be_valid
    end
  end

  describe "auto vs manual scopes" do
    fab!(:auto_grant) { Fabricate(:sage_expertise, auto: true) }
    fab!(:manual_grant) { Fabricate(:sage_expertise, auto: false) }

    it "separates automatic and manual grants" do
      expect(described_class.automatic).to contain_exactly(auto_grant)
      expect(described_class.manual).to contain_exactly(manual_grant)
    end
  end
end
