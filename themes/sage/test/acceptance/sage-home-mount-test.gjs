import { visit } from "@ember/test-helpers";
import { test } from "qunit";
import { acceptance } from "discourse/tests/helpers/qunit-helpers";

acceptance("SAGE theme | Homepage mount", function () {
  test("renders .sage-home and applies the sage-homepage body class", async function (assert) {
    await visit("/");

    assert
      .dom(".sage-home")
      .exists("the custom homepage root element is rendered");
    assert.true(
      document.body.classList.contains("sage-homepage"),
      "the sage-homepage body class is applied"
    );
  });
});
