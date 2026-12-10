# frozen_string_literal: true

class CreateSageExpertise < ActiveRecord::Migration[8.1]
  def change
    create_table :sage_expertise do |t|
      t.integer :user_id, null: false
      t.integer :tag_id, null: false
      t.integer :granted_by_id
      t.boolean :auto, null: false, default: false
      t.timestamps
    end

    # One expertise record per (user, tag).
    add_index :sage_expertise, %i[user_id tag_id], unique: true
    # "who are the experts for this tag".
    add_index :sage_expertise, :tag_id
  end
end
