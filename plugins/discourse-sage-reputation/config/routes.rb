# frozen_string_literal: true

DiscourseSageReputation::Engine.routes.draw do
  # Tag names can contain dots (e.g. "asp.net"), so match non-greedily and pin
  # the format, exactly as core's tag routes do, or Rails folds ".json" into the
  # tag name and the route 404s.
  constraints(tag_name: %r{[^/]+?}, format: %w[json]) do
    get "/experts/tag/:tag_name" => "experts#by_tag"
    get "/leaderboard/:tag_name" => "experts#leaderboard"
  end
  get "/experts/user/:username" => "experts#by_user", :format => :json
  post "/experts" => "experts#grant"
  delete "/experts" => "experts#revoke"
end

Discourse::Application.routes.draw do
  mount ::DiscourseSageReputation::Engine, at: "sage-rep"

  # Top-level page path for the client leaderboard route, so it cold-loads and
  # survives refresh. The engine's JSON endpoints above live under /sage-rep.
  get "/experts/:tag_name" => "discourse_sage_reputation/experts#page",
      :constraints => {
        tag_name: %r{[^/]+?},
      }
end
