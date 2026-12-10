# frozen_string_literal: true

RSpec.describe DiscourseSageReputation::RevokeExpertise do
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

    context "when the actor is not staff" do
      let(:dependencies) { { guardian: Fabricate(:user).guardian } }

      it { is_expected.to fail_a_policy(:can_manage_expertise) }
    end

    context "when a grant exists" do
      before { Fabricate(:sage_expertise, user: target, tag:) }

      it { is_expected.to run_successfully }

      it "removes the grant" do
        expect { result }.to change { DiscourseSageReputation::Expertise.count }.by(-1)
      end
    end

    context "when no grant exists" do
      it { is_expected.to run_successfully }

      it "changes nothing" do
        expect { result }.not_to change { DiscourseSageReputation::Expertise.count }
      end
    end
  end
end
