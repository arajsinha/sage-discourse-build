import { visit } from "@ember/test-helpers";
import { test } from "qunit";
import { acceptance } from "discourse/tests/helpers/qunit-helpers";

const LATEST_FIXTURE = {
  topic_list: {
    topics: [
      {
        id: 101,
        slug: "cap-authentication-guide",
        title: "CAP authentication guide",
        category_id: 1,
        last_posted_at: "2026-12-01T10:00:00.000Z",
        bumped_at: "2026-12-01T10:00:00.000Z",
      },
      {
        id: 202,
        slug: "kyma-api-rule-setup",
        title: "Kyma API rule setup",
        category_id: 2,
        last_posted_at: "2026-12-02T14:00:00.000Z",
        bumped_at: "2026-12-02T14:00:00.000Z",
      },
    ],
  },
};

const TOP_FIXTURE = {
  topic_list: {
    topics: [
      {
        id: 301,
        slug: "hana-connection-pooling",
        title: "HANA connection pooling",
        category_id: 1,
        last_posted_at: "2026-12-01T08:00:00.000Z",
        bumped_at: "2026-12-01T08:00:00.000Z",
      },
    ],
  },
};

const CATEGORIES_FIXTURE = {
  category_list: {
    categories: [
      {
        id: 1,
        slug: "cap",
        name: "CAP",
        topic_count: 42,
        color: "0088cc",
        parent_category_id: null,
      },
      {
        id: 2,
        slug: "kyma",
        name: "Kyma",
        topic_count: 18,
        color: "009900",
        parent_category_id: null,
      },
    ],
  },
};

const ABOUT_FIXTURE = {
  about: {
    title: "SAGE Forum",
    description: "SAP knowledge forum",
    stats: {
      topic_count: 1234,
      post_count: 5678,
      user_count: 999,
    },
  },
};

const DIRECTORY_FIXTURE = {
  directory_items: [
    {
      id: 1,
      likes_received: 500,
      user: {
        username: "jdoe",
        name: "Jane Doe",
        avatar_template: "/images/avatar.png",
      },
    },
  ],
  meta: { total_rows_directory_items: 1 },
};

acceptance("SAGE theme | Homepage integration", function (needs) {
  needs.pretender((server, helper) => {
    server.get("/about.json", () => helper.response(ABOUT_FIXTURE));
    server.get("/latest.json", () => helper.response(LATEST_FIXTURE));
    server.get("/categories.json", () => helper.response(CATEGORIES_FIXTURE));
    server.get("/top.json", () => helper.response(TOP_FIXTURE));
    server.get("/directory_items.json", () =>
      helper.response(DIRECTORY_FIXTURE)
    );
  });

  test("renders every homepage section", async function (assert) {
    await visit("/");

    assert.dom(".sage-home").exists("root .sage-home wrapper is present");

    // Hero band: SageHero
    assert
      .dom(".sage-hero")
      .exists(".sage-hero (SageHero) renders inside the hero band");
    assert
      .dom(".sage-stat-strip")
      .exists(".sage-stat-strip is rendered inside SageHero");
    assert
      .dom(".sage-search")
      .exists(".sage-search is rendered inside SageHero");
    assert
      .dom(".sage-knowledge-wave")
      .exists(".sage-knowledge-wave is rendered inside SageHero");

    // Hero band: SageActivityRail
    assert
      .dom(".sage-activity-rail")
      .exists(".sage-activity-rail (SageActivityRail) renders in the hero band");

    // Domains row
    assert
      .dom(".sage-domains")
      .exists(".sage-domains (SageDomains) renders in the domains row");

    // 3-col band
    assert
      .dom(".sage-trending")
      .exists(".sage-trending (SageTrending) renders in the 3-col band");
    assert
      .dom(".sage-recent")
      .exists(".sage-recent (SageRecent) renders in the 3-col band");
    assert
      .dom(".sage-contributors")
      .exists(".sage-contributors (SageContributors) renders in the 3-col band");
  });

  test("hero band renders two direct children: hero and activity rail", async function (assert) {
    await visit("/");

    assert
      .dom(".sage-home__hero-band .sage-hero")
      .exists("SageHero is a child of .sage-home__hero-band");
    assert
      .dom(".sage-home__hero-band .sage-activity-rail")
      .exists("SageActivityRail is a child of .sage-home__hero-band");
  });

  test("three layout band sections are all present under .sage-home", async function (assert) {
    await visit("/");

    assert
      .dom(".sage-home__hero-band")
      .exists(".sage-home__hero-band section is present");
    assert
      .dom(".sage-home__domains-row")
      .exists(".sage-home__domains-row section is present");
    assert
      .dom(".sage-home__three-col-band")
      .exists(".sage-home__three-col-band section is present");

    // All three sections must be direct children of .sage-home.
    const home = document.querySelector(".sage-home");
    const sections = home
      ? Array.from(home.children).map((el) => el.className)
      : [];
    assert.true(
      sections.includes("sage-home__hero-band"),
      "hero-band is a direct .sage-home child"
    );
    assert.true(
      sections.includes("sage-home__domains-row"),
      "domains-row is a direct .sage-home child"
    );
    assert.true(
      sections.includes("sage-home__three-col-band"),
      "three-col-band is a direct .sage-home child"
    );
  });

  test("3-col band renders trending, recent, and contributors as children", async function (assert) {
    await visit("/");

    assert
      .dom(".sage-home__three-col-band .sage-trending")
      .exists("SageTrending is a child of .sage-home__three-col-band");
    assert
      .dom(".sage-home__three-col-band .sage-recent")
      .exists("SageRecent is a child of .sage-home__three-col-band");
    assert
      .dom(".sage-home__three-col-band .sage-contributors")
      .exists("SageContributors is a child of .sage-home__three-col-band");
  });

  test("sage-homepage body class is applied", async function (assert) {
    await visit("/");

    assert.true(
      document.body.classList.contains("sage-homepage"),
      "body carries the sage-homepage class"
    );
  });
});
