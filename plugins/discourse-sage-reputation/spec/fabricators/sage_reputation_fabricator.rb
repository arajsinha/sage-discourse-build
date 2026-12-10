# frozen_string_literal: true

Fabricator(:sage_reputation_event, from: "DiscourseSageReputation::ReputationEvent") do
  user
  tag
  points 10
  reason "vote_up"
  source_type "post_voting_vote"
  source_id { sequence(:source_id) { |i| i + 1 } }
end

Fabricator(:sage_reputation_score, from: "DiscourseSageReputation::ReputationScore") do
  user
  tag
  score 0
  event_count 0
end

Fabricator(:sage_expertise, from: "DiscourseSageReputation::Expertise") do
  user
  tag
end
