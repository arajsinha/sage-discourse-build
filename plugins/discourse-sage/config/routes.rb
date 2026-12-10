# frozen_string_literal: true

DiscourseSage::Engine.routes.draw do
  # GET /sage/ku/:post_id -> KU knowledge-panel JSON (item 2).
  get "/ku/:post_id" => "knowledge_panel#show", constraints: { post_id: /\d+/ }

  # GET /sage/contributors(.json) -> public top-contributors leaderboard (homepage).
  get "/contributors" => "contributors#index"

  # GET /sage/knowledge/search -> agent semantic search (cq-envelope JSON).
  get "/knowledge/search" => "knowledge#search"
end

Discourse::Application.routes.draw do
  # item 2: mount the plugin engine at /sage (serves /sage/ku/:post_id).
  mount ::DiscourseSage::Engine, at: "/sage"

  # item 4: staff-only usage analytics endpoint. Drawn on the main app router so the
  # StaffConstraint rejects non-staff at the routing layer; the controller re-asserts staff.
  get "/sage/analytics" => "discourse_sage/analytics#index",
      constraints: StaffConstraint.new,
      format: false,
      defaults: { format: :json }
end
