# frozen_string_literal: true

RSpec.describe DiscourseSageReputation::ExpertsController do
  fab!(:tag)
  fab!(:expert, :user)
  fab!(:admin)

  before do
    SiteSetting.sage_reputation_enabled = true
    SiteSetting.tagging_enabled = true
  end

  describe "GET #by_tag" do
    before do
      Fabricate(:sage_expertise, user: expert, tag:, auto: true)
      Fabricate(:sage_reputation_score, user: expert, tag:, score: 120)
    end

    it "lists experts with their score" do
      get "/sage-rep/experts/tag/#{tag.name}.json"

      expect(response.status).to eq(200)
      data = response.parsed_body["experts"]
      expect(data.size).to eq(1)
      expect(data.first["username"]).to eq(expert.username)
      expect(data.first["score"]).to eq(120)
    end

    it "404s for an unknown tag" do
      get "/sage-rep/experts/tag/nope.json"
      expect(response.status).to eq(404)
    end

    it "handles tag names with dots and special characters" do
      special = Fabricate(:tag, name: "asp.net")
      sme = Fabricate(:user)
      Fabricate(:sage_expertise, user: sme, tag: special, auto: true)

      get "/sage-rep/experts/tag/asp.net.json"

      expect(response.status).to eq(200)
      expect(response.parsed_body["experts"].first["username"]).to eq(sme.username)
    end
  end

  describe "GET #by_user" do
    before do
      Fabricate(:sage_expertise, user: expert, tag:)
      sign_in(expert)
    end

    it "lists the user's expertise tags" do
      get "/sage-rep/experts/user/#{expert.username}.json"

      expect(response.status).to eq(200)
      expect(response.parsed_body["expertise"].first["tag_name"]).to eq(tag.name)
    end
  end

  describe "GET #leaderboard" do
    before do
      Fabricate(:sage_reputation_score, user: expert, tag:, score: 90)
      Fabricate(:sage_reputation_score, tag:, score: 30)
    end

    it "ranks by score" do
      get "/sage-rep/leaderboard/#{tag.name}.json"

      expect(response.status).to eq(200)
      scores = response.parsed_body["leaderboard"].map { |e| e["score"] }
      expect(scores).to eq([90, 30])
    end
  end

  describe "POST #grant" do
    let(:body) { { user_id: expert.id, tag_id: tag.id } }

    context "when staff" do
      before { sign_in(admin) }

      it "grants and returns 201" do
        expect { post "/sage-rep/experts.json", params: body }.to change {
          DiscourseSageReputation::Expertise.count
        }.by(1)
        expect(response.status).to eq(201)
      end

      it "records the grant as manual with the actor" do
        post "/sage-rep/experts.json", params: body
        record = DiscourseSageReputation::Expertise.last
        expect(record.auto).to eq(false)
        expect(record.granted_by_id).to eq(admin.id)
      end
    end

    context "when a regular user" do
      before { sign_in(Fabricate(:user)) }

      it "is forbidden" do
        post "/sage-rep/experts.json", params: body
        expect(response.status).to eq(403)
      end
    end

    context "when anonymous" do
      it "is forbidden" do
        post "/sage-rep/experts.json", params: body
        expect(response.status).to eq(403)
      end
    end
  end

  describe "DELETE #revoke" do
    before { Fabricate(:sage_expertise, user: expert, tag:) }

    context "when staff" do
      before { sign_in(admin) }

      it "revokes and returns 204" do
        expect {
          delete "/sage-rep/experts.json", params: { user_id: expert.id, tag_id: tag.id }
        }.to change { DiscourseSageReputation::Expertise.count }.by(-1)
        expect(response.status).to eq(204)
      end
    end

    context "when a regular user" do
      before { sign_in(Fabricate(:user)) }

      it "is forbidden and changes nothing" do
        expect {
          delete "/sage-rep/experts.json", params: { user_id: expert.id, tag_id: tag.id }
        }.not_to change { DiscourseSageReputation::Expertise.count }
        expect(response.status).to eq(403)
      end
    end
  end
end
