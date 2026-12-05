import { assertEquals } from "jsr:@std/assert@1";
import { verifyTelegramWebAppData } from "./telegram_webapp_auth.ts";

async function signInitData(
  values: Record<string, string>,
  botToken: string,
): Promise<string> {
  const encoder = new TextEncoder();
  const sign = async (keyBytes: Uint8Array, value: string) => {
    const key = await crypto.subtle.importKey(
      "raw",
      keyBytes,
      { name: "HMAC", hash: "SHA-256" },
      false,
      ["sign"],
    );
    return new Uint8Array(await crypto.subtle.sign("HMAC", key, encoder.encode(value)));
  };
  const secretKey = await sign(encoder.encode(botToken), "WebAppData");
  const dataCheckString = Object.entries(values)
    .sort(([left], [right]) => left.localeCompare(right))
    .map(([key, value]) => `${key}=${value}`)
    .join("\n");
  const hash = Array.from(await sign(secretKey, dataCheckString), (byte) =>
    byte.toString(16).padStart(2, "0")
  ).join("");
  return new URLSearchParams({ ...values, hash }).toString();
}

Deno.test("accepts fresh Telegram-signed Web App identity", async () => {
  const now = 1_800_000_000;
  const rawData = await signInitData({
    auth_date: String(now),
    user: JSON.stringify({ id: 123456789 }),
  }, "test-bot-token");

  assertEquals(
    await verifyTelegramWebAppData(rawData, "test-bot-token", now),
    { id: 123456789 },
  );
});

Deno.test("rejects tampered, stale, future, or ambiguous init data", async () => {
  const now = 1_800_000_000;
  const signed = await signInitData({
    auth_date: String(now),
    user: JSON.stringify({ id: 123456789 }),
  }, "test-bot-token");

  assertEquals(
    await verifyTelegramWebAppData(`${signed}&user=%7B%22id%22%3A1%7D`, "test-bot-token", now),
    null,
  );
  assertEquals(
    await verifyTelegramWebAppData(
      await signInitData({
        auth_date: String(now - 3601),
        user: JSON.stringify({ id: 123456789 }),
      }, "test-bot-token"),
      "test-bot-token",
      now,
    ),
    null,
  );
  assertEquals(
    await verifyTelegramWebAppData(
      await signInitData({
        auth_date: String(now + 31),
        user: JSON.stringify({ id: 123456789 }),
      }, "test-bot-token"),
      "test-bot-token",
      now,
    ),
    null,
  );
  assertEquals(await verifyTelegramWebAppData(signed, "wrong-token", now), null);
});
