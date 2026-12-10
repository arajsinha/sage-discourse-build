# frozen_string_literal: true

class CreateSageReputationEvents < ActiveRecord::Migration[8.1]
  def change
    create_table :sage_reputation_events do |t|
      t.integer :user_id, null: false
      t.integer :tag_id, null: false
      t.integer :points, null: false
      t.string :reason, null: false
      t.string :source_type, null: false
      t.integer :source_id, null: false
      t.datetime :created_at, null: false
    end

    # "score for this user in this tag" — the rollup reads by (user, tag).
    add_index :sage_reputation_events, %i[user_id tag_id]
    # Idempotent writes: one event per signal source per reason per recipient
    # PER TAG — a single signal legitimately writes one row for each of the
    # post's tags, so tag_id is part of the identity.
    add_index :sage_reputation_events,
              %i[source_type source_id reason user_id tag_id],
              unique: true,
              name: "idx_sage_rep_events_source_uniq"
  end
end
