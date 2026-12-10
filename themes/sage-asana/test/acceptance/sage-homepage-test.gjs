import { visit } from "@ember/test-helpers";
import { test } from "qunit";
import { acceptance } from "discourse/tests/helpers/qunit-helpers";

// Stubs for every endpoint the homepage components fetch on render.
function stubHomepageEndpoints(server, helper) {
  const topics = [
    {
      id: 10,
      slug: "first-topic",
      title: "First topic",
      last_posted_at: "2026-12-01",
    },
    {
      id: 11,
      slug: "second-topic",
      title: "Second topic",
      last_posted_at: "2026-12-02",
    },
  ];
  server.get("/latest.json", () =>
    helper.response({ users: [], topic_list: { topics } })
  );

  server.get("/directory_items.json", () =>
    helper.response({
      directory_items: [
        {
          post_count: 42,
          user: {
            id: 7,
            username: "alice",
            name: "Alice Smith",
            avatar_template: "/letter_avatar_proxy/v4/letter/a/{size}.png",
          },
        },
      ],
    })
  );
}

acceptance("SAGE Forum | Homepage", function (needs) {
  needs.pretender(stubHomepageEndpoints);

  test("renders the homepage sections without the hero or explore grids", async function (assert) {
    await visit("/");

    assert.dom("body.sage-homepage").exists("the custom homepage mounts");
    assert.dom(".custom-search-banner").doesNotExist("no hero banner");
    assert.dom(".product-grid").doesNotExist("no explore by product grid");
    assert
      .dom(".featured-category-boxes")
      .doesNotExist("no explore by role grid");
    assert
      .dom(".custom-topic-list .topic-list-item")
      .exists({ count: 2 }, "latest topics render as rows");
    assert
      .dom(".custom-category-column")
      .exists({ count: 2 }, "both featured panels render");
  });

  test("top contributors list renders a row", async function (assert) {
    await visit("/");

    assert
      .dom(".top-contributors__user")
      .exists({ count: 1 }, "one monthly contributor row renders");
    assert
      .dom(".top-contributors__username")
      .hasText("alice", "contributor username shows");
  });
});

acceptance("SAGE Forum | Homepage (mobile)", function (needs) {
  needs.mobileView();
  needs.pretender(stubHomepageEndpoints);

  test("homepage renders in the mobile view", async function (assert) {
    await visit("/");

    assert.dom("body.sage-homepage").exists("homepage still renders on mobile");
  });
});
