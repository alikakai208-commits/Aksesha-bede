const CODE_ALPHABET = "abcdefghijklmnopqrstuvwxyz0123456789";
const ACCEPTED_BYTE_LIMIT = Math.floor(256 / CODE_ALPHABET.length) *
  CODE_ALPHABET.length;

export type EncryptedCode = {
  ciphertext: string;
  nonce: string;
};

function toBase64(bytes: Uint8Array): string {
  let binary = "";
  for (const byte of bytes) {
    binary += String.fromCharCode(byte);
  }
  return btoa(binary);
}

function fromBase64(value: string): Uint8Array {
  const binary = atob(value);
  return Uint8Array.from(binary, (character) => character.charCodeAt(0));
}

function toArrayBuffer(bytes: Uint8Array): ArrayBuffer {
  const buffer = new ArrayBuffer(bytes.length);
  new Uint8Array(buffer).set(bytes);
  return buffer;
}

async function importEncryptionKey(encodedKey: string): Promise<CryptoKey> {
  const rawKey = fromBase64(encodedKey);
  if (rawKey.length !== 32) {
    throw new Error(
      "The code-delivery encryption key must decode to 32 bytes.",
    );
  }

  return await crypto.subtle.importKey(
    "raw",
    toArrayBuffer(rawKey),
    { name: "AES-GCM" },
    false,
    ["encrypt", "decrypt"],
  );
}

export function generateActivationCode(): string {
  let suffix = "";
  while (suffix.length < 6) {
    const bytes = crypto.getRandomValues(new Uint8Array(16));
    for (const byte of bytes) {
      if (byte >= ACCEPTED_BYTE_LIMIT) {
        continue;
      }
      suffix += CODE_ALPHABET[byte % CODE_ALPHABET.length];
      if (suffix.length === 6) {
        break;
      }
    }
  }
  return `xs${suffix}`;
}

export async function encryptActivationCode(
  code: string,
  orderId: string,
  encodedKey: string,
): Promise<EncryptedCode> {
  const key = await importEncryptionKey(encodedKey);
  const nonce = crypto.getRandomValues(new Uint8Array(12));
  const ciphertext = await crypto.subtle.encrypt(
    {
      name: "AES-GCM",
      iv: toArrayBuffer(nonce),
      additionalData: new TextEncoder().encode(orderId),
    },
    key,
    new TextEncoder().encode(code),
  );

  return {
    ciphertext: toBase64(new Uint8Array(ciphertext)),
    nonce: toBase64(nonce),
  };
}

export async function decryptActivationCode(
  encryptedCode: string,
  nonce: string,
  orderId: string,
  encodedKey: string,
): Promise<string> {
  const key = await importEncryptionKey(encodedKey);
  const plaintext = await crypto.subtle.decrypt(
    {
      name: "AES-GCM",
      iv: toArrayBuffer(fromBase64(nonce)),
      additionalData: new TextEncoder().encode(orderId),
    },
    key,
    toArrayBuffer(fromBase64(encryptedCode)),
  );

  return new TextDecoder().decode(plaintext);
}
