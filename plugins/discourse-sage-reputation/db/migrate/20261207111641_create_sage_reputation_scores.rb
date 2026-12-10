# frozen_string_literal: true

class CreateSageReputationScores < ActiveRecord::Migration[8.1]
  def change
    create_table :sage_reputation_scores do |t|
      t.integer :user_id, null: false
      t.integer :tag_id, null: false
      t.integer :score, null: false, default: 0
      t.integer :event_count, null: false, default: 0
      t.datetime :last_event_at
      t.timestamps
    end

    # One rollup row per (user, tag).
    add_index :sage_reputation_scores, %i[user_id tag_id], unique: true
    # "top experts for this tag" — ranked lookup.
    add_index :sage_reputation_scores, %i[tag_id score]
  end
end
