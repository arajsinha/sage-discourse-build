import { visit } from "@ember/test-helpers";
import { test } from "qunit";
import { acceptance } from "discourse/tests/helpers/qunit-helpers";

const TOPICS_FIXTURE = {
  topic_list: {
    topics: [
      {
        id: 101,
        slug: "cap-authentication-guide",
        title: "CAP authentication guide",
        category_id: 5,
        last_posted_at: "2026-12-01T10:00:00.000Z",
        bumped_at: "2026-12-01T10:00:00.000Z",
      },
      {
        id: 202,
        slug: "kyma-api-rule-setup",
        title: "Kyma API rule setup",
        category_id: 7,
        last_posted_at: "2026-12-02T14:00:00.000Z",
        bumped_at: "2026-12-02T14:00:00.000Z",
      },
    ],
  },
};

const EMPTY_FIXTURE = {
  topic_list: {
    topics: [],
  },
};

acceptance("SAGE theme | SageActivityRail", function (needs) {
  needs.pretender((server, helper) => {
    server.get("/latest.json", () => helper.response(TOPICS_FIXTURE));
  });

  test("renders a row for each topic from /latest.json", async function (assert) {
    await visit("/");

    assert
      .dom(".sage-activity-rail .sage-activity-row")
      .exists({ count: 2 }, "renders one row per topic returned");
  });

  test("first row links to /t/{slug}/{id}", async function (assert) {
    await visit("/");

    assert
      .dom(".sage-activity-rail .sage-activity-row:first-child a")
      .hasAttribute(
        "href",
        "/t/cap-authentication-guide/101",
        "first row links to /t/{slug}/{id}"
      );
  });
});

acceptance("SAGE theme | SageActivityRail — empty state", function (needs) {
  needs.pretender((server, helper) => {
    server.get("/latest.json", () => helper.response(EMPTY_FIXTURE));
  });

  test("shows __empty when topic list is empty", async function (assert) {
    await visit("/");

    assert
      .dom(".sage-activity-rail__empty")
      .exists("empty state element is rendered when there are no topics");
    assert
      .dom(".sage-activity-row")
      .doesNotExist("no rows rendered when topic list is empty");
  });
});
