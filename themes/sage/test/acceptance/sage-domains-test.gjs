import { visit } from "@ember/test-helpers";
import { test } from "qunit";
import { acceptance } from "discourse/tests/helpers/qunit-helpers";

const CATEGORIES_FIXTURE = {
  category_list: {
    categories: [
      {
        id: 1,
        slug: "cap",
        name: "CAP",
        topic_count: 42,
        color: "0f7d4e",
        parent_category_id: null,
      },
      {
        id: 2,
        slug: "kyma",
        name: "Kyma",
        // topic_count intentionally absent — should render as "0 items"
        // color intentionally absent — should apply --fallback class
        parent_category_id: null,
      },
    ],
  },
};

const EMPTY_FIXTURE = {
  category_list: {
    categories: [],
  },
};

acceptance("SAGE theme | SageDomains", function (needs) {
  needs.pretender((server, helper) => {
    server.get("/categories.json", () => helper.response(CATEGORIES_FIXTURE));
  });

  test("renders a card for each top-level category", async function (assert) {
    await visit("/");

    assert
      .dom(".sage-domain-card")
      .exists({ count: 2 }, "renders one card per top-level category");
  });

  test("card with missing topic_count shows '0 items'", async function (assert) {
    await visit("/");

    assert
      .dom(".sage-domain-card:nth-child(2)")
      .containsText("0 items", "missing topic_count renders as 0 items");
  });

  test("card with missing color applies fallback swatch class", async function (assert) {
    await visit("/");

    assert
      .dom(".sage-domain-card:nth-child(2) .sage-domain-card__swatch")
      .hasClass(
        "sage-domain-card__swatch--fallback",
        "missing color applies the fallback swatch class"
      );
  });
});

acceptance("SAGE theme | SageDomains — empty state", function (needs) {
  needs.pretender((server, helper) => {
    server.get("/categories.json", () => helper.response(EMPTY_FIXTURE));
  });

  test("renders __empty when category list is empty", async function (assert) {
    await visit("/");

    assert
      .dom(".sage-domains__empty")
      .exists("empty state element is rendered when there are no categories");
    assert
      .dom(".sage-domain-card")
      .doesNotExist("no cards rendered when category list is empty");
  });
});
