import {
  decryptActivationCode,
  encryptActivationCode,
  generateActivationCode,
} from "./code_crypto.ts";

const TEST_KEY = btoa(String.fromCharCode(...new Uint8Array(32).fill(7)));

Deno.test("generates activation codes in the existing app format", () => {
  for (let attempt = 0; attempt < 100; attempt += 1) {
    if (!/^xs[a-z0-9]{6}$/.test(generateActivationCode())) {
      throw new Error("Generated code does not match the Android format.");
    }
  }
});

Deno.test("encrypts code delivery payloads for a specific order", async () => {
  const code = "xsabc123";
  const orderId = "order-123";
  const encrypted = await encryptActivationCode(code, orderId, TEST_KEY);

  const decrypted = await decryptActivationCode(
    encrypted.ciphertext,
    encrypted.nonce,
    orderId,
    TEST_KEY,
  );
  if (decrypted !== code) {
    throw new Error("Encrypted delivery payload did not round-trip.");
  }

  let rejectedWrongOrder = false;
  try {
    await decryptActivationCode(
      encrypted.ciphertext,
      encrypted.nonce,
      "different-order",
      TEST_KEY,
    );
  } catch {
    rejectedWrongOrder = true;
  }
  if (!rejectedWrongOrder) {
    throw new Error("A payload must not decrypt for a different order.");
  }
});

Deno.test("rejects encryption keys with the wrong size", async () => {
  let rejectedShortKey = false;
  try {
    await encryptActivationCode("xsabc123", "order-123", btoa("short"));
  } catch {
    rejectedShortKey = true;
  }
  if (!rejectedShortKey) {
    throw new Error("A short encryption key must be rejected.");
  }
});
