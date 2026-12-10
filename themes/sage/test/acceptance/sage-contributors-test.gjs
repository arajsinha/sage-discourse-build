import { visit } from "@ember/test-helpers";
import { test } from "qunit";
import { acceptance } from "discourse/tests/helpers/qunit-helpers";

const DIRECTORY_FIXTURE = {
  directory_items: [
    {
      id: 1,
      likes_received: 42,
      user: {
        username: "alice",
        name: "Alice Smith",
        avatar_template: "/user_avatar/alice/{size}.png",
      },
    },
    {
      id: 2,
      likes_received: 37,
      user: {
        username: "bob",
        name: "Bob Jones",
        avatar_template: "/user_avatar/bob/{size}.png",
      },
    },
  ],
  meta: { total_rows_directory_items: 2 },
};

const EMPTY_FIXTURE = {
  directory_items: [],
  meta: { total_rows_directory_items: 0 },
};

acceptance("SAGE theme | SageContributors", function (needs) {
  needs.pretender((server, helper) => {
    server.get("/directory_items.json", () =>
      helper.response(DIRECTORY_FIXTURE)
    );
  });

  test("renders a row for each contributor from /directory_items.json", async function (assert) {
    await visit("/");

    assert
      .dom(".sage-contributors .sage-contributor")
      .exists({ count: 2 }, "renders one row per contributor returned");
  });

  test("each row shows the username", async function (assert) {
    await visit("/");

    assert
      .dom(".sage-contributors .sage-contributor:first-child .sage-contributor__username")
      .hasText("alice", "first contributor username is rendered");
  });
});

acceptance("SAGE theme | SageContributors — empty state", function (needs) {
  needs.pretender((server, helper) => {
    server.get("/directory_items.json", () => helper.response(EMPTY_FIXTURE));
  });

  test("shows __empty when no contributors are returned", async function (assert) {
    await visit("/");

    assert
      .dom(".sage-contributors__empty")
      .exists("empty state element is rendered when there are no contributors");
    assert
      .dom(".sage-contributor")
      .doesNotExist("no contributor rows rendered when list is empty");
  });
});
