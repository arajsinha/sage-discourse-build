import { array } from "@ember/helper";
import { render } from "@ember/test-helpers";
import { module, test } from "qunit";
import { setupRenderingTest } from "discourse/tests/helpers/component-test";
import pretender, { response } from "discourse/tests/helpers/create-pretender";
import SageExpertBadge from "discourse/plugins/discourse-sage-reputation/discourse/components/sage-expert-badge";
import { resetExpertsCache } from "discourse/plugins/discourse-sage-reputation/discourse/lib/experts";

module("Integration | Component | SageExpertBadge", function (hooks) {
  setupRenderingTest(hooks);

  hooks.beforeEach(() => resetExpertsCache());

  function outletArgs(username, tags) {
    return { post: { username, topic: { tags } } };
  }

  test("shows for an expert on a matching tag", async function (assert) {
    pretender.get("/sage-rep/experts/tag/hana", () =>
      response({ experts: [{ username: "priya", auto: true, score: 120 }] })
    );

    await render(
      <template>
        <SageExpertBadge @outletArgs={{outletArgs "priya" (array "hana")}} />
      </template>
    );

    assert.dom(".sage-expert-badge").exists("badge renders for the expert");
  });

  test("hidden for a non-expert", async function (assert) {
    pretender.get("/sage-rep/experts/tag/hana", () =>
      response({ experts: [{ username: "priya", auto: true, score: 120 }] })
    );

    await render(
      <template>
        <SageExpertBadge @outletArgs={{outletArgs "raj" (array "hana")}} />
      </template>
    );

    assert.dom(".sage-expert-badge").doesNotExist("no badge for a non-expert");
  });

  test("hidden when the topic has no tags", async function (assert) {
    await render(
      <template>
        <SageExpertBadge @outletArgs={{outletArgs "priya" (array)}} />
      </template>
    );

    assert.dom(".sage-expert-badge").doesNotExist("no badge without tags");
  });
});
