import { visit } from "@ember/test-helpers";
import { test } from "qunit";
import { acceptance } from "discourse/tests/helpers/qunit-helpers";

acceptance("SAGE theme boots", function (needs) {
  needs.user();

  test("the route loads and the brand token is registered", async function (assert) {
    await visit("/");

    // The custom homepage body class is applied by SageHome (Task 2).
    assert.true(
      document.body.classList.contains("sage-homepage"),
      "sage-homepage body class is applied by the SageHome component"
    );

    // The --color-brand token must equal the SAGE green from index.css.
    const brand = getComputedStyle(document.documentElement)
      .getPropertyValue("--color-brand")
      .trim();
    assert.strictEqual(
      brand,
      "#0f7d4e",
      "--color-brand is the SAGE green (#0f7d4e) from the ported token sheet"
    );
  });
});
