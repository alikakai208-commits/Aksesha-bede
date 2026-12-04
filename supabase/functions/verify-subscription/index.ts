import { withSupabase } from "npm:@supabase/server@1";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function jsonResponse(status: string, httpStatus = 200): Response {
  return Response.json(
    { status },
    {
      status: httpStatus,
      headers: corsHeaders,
    },
  );
}

async function sha256Hex(value: string): Promise<string> {
  const digest = await crypto.subtle.digest(
    "SHA-256",
    new TextEncoder().encode(value),
  );
  return Array.from(new Uint8Array(digest), (byte) =>
    byte.toString(16).padStart(2, "0")
  ).join("");
}

const handler = withSupabase(
  { auth: "publishable" },
  async (request, context) => {
    if (request.method !== "POST") {
      return jsonResponse("invalid_request", 405);
    }

    const body = await request.text();
    if (body.length > 1024) {
      return jsonResponse("invalid_request", 400);
    }

    let code: unknown;
    try {
      code = JSON.parse(body)?.code;
    } catch {
      return jsonResponse("invalid_request", 400);
    }

    if (typeof code !== "string" || !/^xs[a-z0-9]{6}$/.test(code)) {
      return jsonResponse("invalid_request", 400);
    }

    const clientIp =
      request.headers.get("cf-connecting-ip") ??
      request.headers.get("x-real-ip") ??
      request.headers.get("x-forwarded-for")?.split(",")[0].trim() ??
      "unknown";

    const sourceHash = await sha256Hex(`subscription-attempt:${clientIp}`);
    const { data, error } = await context.supabaseAdmin.rpc(
      "redeem_subscription_code",
      {
        p_code: code,
        p_source_hash: sourceHash,
      },
    );

    if (error) {
      console.error("Subscription verification database request failed:", error.message);
      return jsonResponse("unavailable", 503);
    }

    if (data === "rate_limited") {
      return jsonResponse("rate_limited", 429);
    }
    if (data === "activated") {
      return jsonResponse("activated");
    }
    if (data === "invalid") {
      return jsonResponse("invalid");
    }

    console.error("Subscription verification returned an unexpected result.");
    return jsonResponse("unavailable", 503);
  },
);

export default {
  fetch(request: Request): Promise<Response> | Response {
    if (request.method === "OPTIONS") {
      return new Response("ok", { headers: corsHeaders });
    }
    return handler(request);
  },
};
