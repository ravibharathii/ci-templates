import { expect, test } from "vitest";

import { minutesLabel } from "../src/minutes";

// The hour branch is deliberately untested: the coverage thresholds must fail this project.
test("under an hour", () => {
  expect(minutesLabel(45)).toBe("45 min");
});
