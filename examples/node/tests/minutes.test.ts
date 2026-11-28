import { expect, test } from "vitest";

import { minutesLabel } from "../src/minutes";

test("under an hour", () => {
  expect(minutesLabel(45)).toBe("45 min");
});

test("an hour or more", () => {
  expect(minutesLabel(90)).toBe("1 h 30 min");
});
