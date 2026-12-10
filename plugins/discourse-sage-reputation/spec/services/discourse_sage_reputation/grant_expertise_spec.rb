# frozen_string_literal: true

RSpec.describe DiscourseSageReputation::GrantExpertise do
  describe described_class::Contract, type: :model do
    it { is_expected.to validate_presence_of(:user_id) }
    it { is_expected.to validate_presence_of(:tag_id) }
  end

  describe ".call" do
    subject(:result) { described_class.call(params:, **dependencies) }

    fab!(:tag)
    fab!(:target, :user)
    fab!(:admin)

    let(:params) { { user_id: target.id, tag_id: tag.id } }
    let(:dependencies) { { guardian: admin.guardian } }

    context "when the user is not found" do
      let(:params) { super().merge(user_id: -9999) }

      it { is_expected.to fail_to_find_a_model(:user) }
    end

    context "when the tag is not found" do
      let(:params) { super().merge(tag_id: -9999) }

      it { is_expected.to fail_to_find_a_model(:tag) }
    end

    context "when the actor is not staff" do
      let(:dependencies) { { guardian: Fabricate(:user).guardian } }

      it { is_expected.to fail_a_policy(:can_manage_expertise) }
    end

    context "when everything is ok" do
      it { is_expected.to run_successfully }

      it "creates a manual grant with the actor" do
        result
        record = DiscourseSageReputation::Expertise.find_by(user: target, tag:)
        expect(record).to have_attributes(auto: false, granted_by_id: admin.id)
      end

      it "is idempotent" do
        described_class.call(params:, **dependencies)
        expect { result }.not_to change { DiscourseSageReputation::Expertise.count }
      end
    end
  end
end
