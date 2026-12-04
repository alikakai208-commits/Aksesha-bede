export function constantTimeEqual(left: string, right: string): boolean {
  const leftBytes = new TextEncoder().encode(left);
  const rightBytes = new TextEncoder().encode(right);
  let difference = leftBytes.length ^ rightBytes.length;
  const length = Math.max(leftBytes.length, rightBytes.length);

  for (let index = 0; index < length; index += 1) {
    difference |= (leftBytes[index] ?? 0) ^ (rightBytes[index] ?? 0);
  }

  return difference === 0;
}

export function isTelegramUpdate(
  value: unknown,
): value is { update_id: number } {
  if (typeof value !== "object" || value === null || !("update_id" in value)) {
    return false;
  }

  const updateId = value.update_id;
  return typeof updateId === "number" && Number.isSafeInteger(updateId) &&
    updateId >= 0;
}

export function parseStartPayload(text: unknown): string | null {
  if (typeof text !== "string") {
    return null;
  }

  const match = /^\/start(?:@\w+)?(?:\s+(\S+))?$/.exec(text.trim());
  if (!match) {
    return null;
  }

  const payload = match[1] ?? "";
  return payload.length <= 64 && /^[A-Za-z0-9_-]*$/.test(payload)
    ? payload
    : "";
}
