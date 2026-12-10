import { visit } from "@ember/test-helpers";
import { test } from "qunit";
import { acceptance } from "discourse/tests/helpers/qunit-helpers";

const TRENDING_FIXTURE = {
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

const LATEST_FIXTURE = {
  topic_list: {
    topics: [
      {
        id: 301,
        slug: "hana-connection-tips",
        title: "HANA connection tips",
        category_id: 3,
        last_posted_at: "2026-12-03T08:00:00.000Z",
        bumped_at: "2026-12-03T08:00:00.000Z",
      },
      {
        id: 402,
        slug: "btp-destinations-explained",
        title: "BTP destinations explained",
        category_id: 9,
        last_posted_at: "2026-12-04T12:00:00.000Z",
        bumped_at: "2026-12-04T12:00:00.000Z",
      },
    ],
  },
};

const EMPTY_FIXTURE = {
  topic_list: {
    topics: [],
  },
};

acceptance("SAGE theme | SageTrending + SageRecent columns", function (needs) {
  needs.pretender((server, helper) => {
    server.get("/top.json", () => helper.response(TRENDING_FIXTURE));
    server.get("/latest.json", () => helper.response(LATEST_FIXTURE));
  });

  test("renders 2 knowledge rows in .sage-trending", async function (assert) {
    await visit("/");

    assert
      .dom(".sage-trending .sage-knowledge-row")
      .exists({ count: 2 }, "renders one row per trending topic");
  });

  test("renders 2 knowledge rows in .sage-recent", async function (assert) {
    await visit("/");

    assert
      .dom(".sage-recent .sage-knowledge-row")
      .exists({ count: 2 }, "renders one row per recent topic");
  });
});

acceptance(
  "SAGE theme | SageTrending + SageRecent columns — empty state",
  function (needs) {
    needs.pretender((server, helper) => {
      server.get("/top.json", () => helper.response(EMPTY_FIXTURE));
      server.get("/latest.json", () => helper.response(EMPTY_FIXTURE));
    });

    test("shows __empty when trending topic list is empty", async function (assert) {
      await visit("/");

      assert
        .dom(".sage-trending__empty")
        .exists("trending empty state is rendered when there are no topics");
      assert
        .dom(".sage-trending .sage-knowledge-row")
        .doesNotExist("no rows rendered in trending when list is empty");
    });

    test("shows __empty when recent topic list is empty", async function (assert) {
      await visit("/");

      assert
        .dom(".sage-recent__empty")
        .exists("recent empty state is rendered when there are no topics");
      assert
        .dom(".sage-recent .sage-knowledge-row")
        .doesNotExist("no rows rendered in recent when list is empty");
    });
  }
);
