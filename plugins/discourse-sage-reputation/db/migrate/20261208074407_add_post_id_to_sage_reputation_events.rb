# frozen_string_literal: true

class AddPostIdToSageReputationEvents < ActiveRecord::Migration[8.1]
  def change
    add_column :sage_reputation_events, :post_id, :integer
    # "all reputation from this post" — used to reverse points when a post is
    # destroyed, regardless of which signal (vote/accept/reaction) produced them.
    add_index :sage_reputation_events, :post_id
  end
end
