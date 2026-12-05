export type TelegramWebAppUser = {
  id: number;
};

const MAX_INIT_DATA_AGE_SECONDS = 60 * 60;
const MAX_FUTURE_SKEW_SECONDS = 30;

async function hmacSha256(keyBytes: Uint8Array, value: string): Promise<Uint8Array> {
  const key = await crypto.subtle.importKey(
    "raw",
    keyBytes,
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signature = await crypto.subtle.sign(
    "HMAC",
    key,
    new TextEncoder().encode(value),
  );
  return new Uint8Array(signature);
}

function toHex(bytes: Uint8Array): string {
  return Array.from(bytes, (byte) => byte.toString(16).padStart(2, "0")).join("");
}

function constantTimeEqual(left: string, right: string): boolean {
  if (left.length !== right.length) return false;
  let difference = 0;
  for (let index = 0; index < left.length; index += 1) {
    difference |= left.charCodeAt(index) ^ right.charCodeAt(index);
  }
  return difference === 0;
}

export async function verifyTelegramWebAppData(
  rawData: string,
  botToken: string,
  nowSeconds = Math.floor(Date.now() / 1000),
): Promise<TelegramWebAppUser | null> {
  if (!rawData || rawData.length > 8192 || !botToken) return null;

  const params = new URLSearchParams(rawData);
  const entries = Array.from(params.entries());
  if (entries.length < 3 || new Set(entries.map(([key]) => key)).size !== entries.length) {
    return null;
  }

  const suppliedHash = params.get("hash");
  const authDateValue = params.get("auth_date");
  const userValue = params.get("user");
  if (
    !suppliedHash || !/^[0-9a-f]{64}$/i.test(suppliedHash) ||
    !authDateValue || !userValue
  ) {
    return null;
  }

  const authDate = Number(authDateValue);
  if (
    !Number.isSafeInteger(authDate) ||
    nowSeconds - authDate > MAX_INIT_DATA_AGE_SECONDS ||
    authDate - nowSeconds > MAX_FUTURE_SKEW_SECONDS
  ) {
    return null;
  }

  let parsedUser: unknown;
  try {
    parsedUser = JSON.parse(userValue);
  } catch {
    return null;
  }
  if (
    typeof parsedUser !== "object" || parsedUser === null ||
    !("id" in parsedUser) || typeof parsedUser.id !== "number" ||
    !Number.isSafeInteger(parsedUser.id) || parsedUser.id <= 0
  ) {
    return null;
  }

  const dataCheckString = entries
    .filter(([key]) => key !== "hash")
    .sort(([left], [right]) => left.localeCompare(right))
    .map(([key, value]) => `${key}=${value}`)
    .join("\n");
  const secretKey = await hmacSha256(
    new TextEncoder().encode(botToken),
    "WebAppData",
  );
  const calculatedHash = toHex(await hmacSha256(secretKey, dataCheckString));
  if (!constantTimeEqual(calculatedHash, suppliedHash.toLowerCase())) return null;

  return { id: parsedUser.id };
}
