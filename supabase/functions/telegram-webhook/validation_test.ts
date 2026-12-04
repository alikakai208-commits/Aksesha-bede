import {
  constantTimeEqual,
  isTelegramUpdate,
  parseStartPayload,
} from "./validation.ts";

Deno.test("compares webhook secrets without accepting unequal values", () => {
  if (!constantTimeEqual("secret_token", "secret_token")) {
    throw new Error("Equal secrets should match.");
  }
  if (constantTimeEqual("secret_token", "secret_tokeN")) {
    throw new Error("Different secrets must not match.");
  }
  if (constantTimeEqual("short", "longer")) {
    throw new Error("Secrets of different lengths must not match.");
  }
});

Deno.test("accepts only safe non-negative Telegram update identifiers", () => {
  if (!isTelegramUpdate({ update_id: 0 })) {
    throw new Error("Zero is a valid update identifier.");
  }
  if (isTelegramUpdate({ update_id: -1 })) {
    throw new Error("Negative update identifiers are invalid.");
  }
  if (isTelegramUpdate({ update_id: Number.MAX_SAFE_INTEGER + 1 })) {
    throw new Error("Unsafe integer identifiers are invalid.");
  }
  if (isTelegramUpdate({ update_id: "12" })) {
    throw new Error("String identifiers are invalid.");
  }
});

Deno.test("parses Telegram start payloads without accepting unrelated commands", () => {
  if (parseStartPayload("/start") !== "") {
    throw new Error("A plain start command should have an empty payload.");
  }
  if (parseStartPayload("/start@AkseshaBot REF_123") !== "REF_123") {
    throw new Error(
      "Bot-specific start commands should preserve valid payloads.",
    );
  }
  if (parseStartPayload("/help") !== null) {
    throw new Error("Unrelated commands must not be treated as start.");
  }
  if (parseStartPayload("/start invalid.payload") !== "") {
    throw new Error(
      "Invalid start payloads should not be used as referral codes.",
    );
  }
});
