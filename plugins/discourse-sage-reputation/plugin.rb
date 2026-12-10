# frozen_string_literal: true

# name: discourse-sage-reputation
# about: Tag-scoped reputation and automatic subject-matter-expert (SME) grants.
#        Reads vote/accept/reaction signals from existing plugins, keeps a
#        per-(user, tag) point ledger on the Stack Overflow model, and grants
#        SME status for a tag once a user crosses a score threshold. Additive;
#        edits no other plugin.
# version: 0.1.0
# authors: SAGE (workstream A)
# required_version: 3.5.0

enabled_site_setting :sage_reputation_enabled

register_asset "stylesheets/sage-reputation.scss"
register_svg_icon "certificate"

module ::DiscourseSageReputation
  PLUGIN_NAME = "discourse-sage-reputation"
end

require_relative "lib/discourse_sage_reputation/engine"

after_initialize do
  require_relative "app/models/discourse_sage_reputation/reputation_event"
  require_relative "app/models/discourse_sage_reputation/reputation_score"
  require_relative "app/models/discourse_sage_reputation/expertise"
  require_relative "app/services/discourse_sage_reputation/action/evaluate_expertise"
  require_relative "app/services/discourse_sage_reputation/action/rebuild_score"
  require_relative "app/services/discourse_sage_reputation/action/purge_post"
  require_relative "app/services/discourse_sage_reputation/record_event"
  require_relative "app/services/discourse_sage_reputation/grant_expertise"
  require_relative "app/services/discourse_sage_reputation/revoke_expertise"
  require_relative "lib/discourse_sage_reputation/listeners"
  require_relative "app/jobs/scheduled/sage_recompute_reputation"

  DiscourseSageReputation::Listeners.wire_votes

  on(:accepted_solution) { |post, _| DiscourseSageReputation::Listeners.on_solution(post) }
  on(:unaccepted_solution) do |post, _|
    DiscourseSageReputation::Listeners.on_solution(post, removed: true)
  end
  on(:post_reaction_toggled) do |post, user, _|
    DiscourseSageReputation::Listeners.on_reaction(post, user)
  end
  on(:post_destroyed) do |post, _opts, _user|
    DiscourseSageReputation::Listeners.on_post_destroyed(post)
  end
end
