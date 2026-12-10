# frozen_string_literal: true

module ::DiscourseSage
  # Top community contributors ranked by imported Stack Overflow reputation
  # (the `so_reputation` user custom field). Read-only, no new tables.
  #
  # Bot/system/staged accounts are excluded using the same convention as
  # DiscourseSage::Analytics: username ending in "_agent", and Discourse
  # system/bot accounts (id < 0, covered by User.real).
  module Contributors
    module_function

    DEFAULT_LIMIT = 5
    MAX_LIMIT = 20

    def top(limit = DEFAULT_LIMIT)
      limit = limit.to_i
      limit = DEFAULT_LIMIT if limit <= 0
      limit = MAX_LIMIT if limit > MAX_LIMIT

      User
        .real
        .activated
        .not_staged
        .where("users.username !~* ?", "_agent$")
        .joins(
          "JOIN user_custom_fields ucf
             ON ucf.user_id = users.id AND ucf.name = 'so_reputation'"
        )
        .joins(
          "LEFT JOIN user_custom_fields ac
             ON ac.user_id = users.id AND ac.name = 'so_answer_count'"
        )
        .order(Arel.sql("NULLIF(ucf.value, '')::int DESC NULLS LAST"))
        .limit(limit)
        .pluck(
          :username,
          :name,
          :uploaded_avatar_id,
          Arel.sql("NULLIF(ucf.value, '')::int"),
          Arel.sql("NULLIF(ac.value, '')::int")
        )
        .map do |username, name, avatar_id, reputation, answer_count|
          {
            username: username,
            name: name,
            avatar_template: User.avatar_template(username, avatar_id),
            so_reputation: reputation,
            so_answer_count: answer_count,
          }
        end
    end
  end
end
