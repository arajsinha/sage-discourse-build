# frozen_string_literal: true

RSpec.describe DiscourseSageReputation::Action::EvaluateExpertise do
  subject(:evaluate) { described_class.call(user_id: user.id, tag_id: tag.id) }

  fab!(:tag)
  fab!(:user)

  before { SiteSetting.sage_sme_threshold = 100 }

  def set_score(value)
    DiscourseSageReputation::ReputationScore.create!(user:, tag:, score: value, event_count: 1)
  end

  context "when the score is at or above the threshold" do
    before { set_score(100) }

    it "auto-grants expertise" do
      expect { evaluate }.to change {
        DiscourseSageReputation::Expertise.where(user:, tag:, auto: true).count
      }.by(1)
    end

    it "does not duplicate an existing grant" do
      DiscourseSageReputation::Expertise.create!(user:, tag:, auto: true)
      expect { evaluate }.not_to change { DiscourseSageReputation::Expertise.count }
    end
  end

  context "when the score is below the threshold" do
    before { set_score(50) }

    it "revokes an existing automatic grant" do
      DiscourseSageReputation::Expertise.create!(user:, tag:, auto: true)
      expect { evaluate }.to change { DiscourseSageReputation::Expertise.count }.by(-1)
    end

    it "leaves a manual grant untouched" do
      DiscourseSageReputation::Expertise.create!(user:, tag:, auto: false)
      expect { evaluate }.not_to change { DiscourseSageReputation::Expertise.count }
    end

    it "grants nothing when there is no record" do
      expect { evaluate }.not_to change { DiscourseSageReputation::Expertise.count }
    end
  end
end
