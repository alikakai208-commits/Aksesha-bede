import { type SupabaseContext, withSupabase } from "npm:@supabase/server@1";

type JsonRecord = Record<string, unknown>;

const setupKey = "telegram_entrypoints_configured";
const botName = "Axseshbot";

function asRecord(value: unknown): JsonRecord | null {
  if (typeof value !== "object" || value === null || Array.isArray(value)) {
    return null;
  }
  return value as JsonRecord;
}

async function telegramRequest(
  token: string,
  method: string,
  payload?: JsonRecord,
): Promise<unknown> {
  const response = await fetch(`https://api.telegram.org/bot${token}/${method}`, {
    method: payload ? "POST" : "GET",
    ...(payload
      ? {
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify(payload),
      }
      : {}),
  });
  const result = asRecord(await response.json());
  if (!response.ok || result?.ok !== true) {
    console.error(`Telegram ${method} failed with status ${response.status}.`);
    throw new Error(`Telegram ${method} failed.`);
  }
  return result.result;
}

async function setup(context: SupabaseContext): Promise<Response> {
  const { data: marker, error: markerError } = await context.supabaseAdmin
    .from("telegram_settings")
    .select("setting_value")
    .eq("setting_key", setupKey)
    .maybeSingle();
  if (markerError) {
    console.error("Telegram setup marker lookup failed:", markerError.message);
    return Response.json({ ok: false }, { status: 503 });
  }
  const markerValue = asRecord(marker?.setting_value);
  const alreadyConfigured = markerValue?.configured === true;
  if (markerValue?.miniapp_menu_configured === true) {
    return Response.json({ ok: true, status: "already_configured" });
  }

  const token = Deno.env.get("TELEGRAM_BOT_TOKEN");
  const secret = Deno.env.get("TELEGRAM_WEBHOOK_SECRET");
  const projectUrl = Deno.env.get("SUPABASE_URL");
  if (!token || !secret || !projectUrl) {
    console.error("Telegram setup secrets are not configured.");
    return Response.json({ ok: false }, { status: 503 });
  }

  const baseUrl = projectUrl.replace(/\/$/, "");
  const webhookUrl = `${baseUrl}/functions/v1/telegram-webhook`;
  let webhookUpdated = false;

  if (!alreadyConfigured) {
    const webhookInfo = asRecord(await telegramRequest(token, "getWebhookInfo"));
    const allowedUpdates = Array.isArray(webhookInfo?.allowed_updates)
      ? webhookInfo.allowed_updates.filter((value): value is string =>
        typeof value === "string"
      )
      : [];
    webhookUpdated = webhookInfo?.url !== webhookUrl ||
      !allowedUpdates.includes("message") ||
      !allowedUpdates.includes("callback_query");
  }

  if (!alreadyConfigured && webhookUpdated) {
    await telegramRequest(token, "setWebhook", {
      url: webhookUrl,
      secret_token: secret,
      allowed_updates: ["message", "callback_query"],
      drop_pending_updates: false,
    });
  }

  await telegramRequest(token, "setChatMenuButton", {
    menu_button: {
      type: "web_app",
      text: "عکسش بده",
      web_app: { url: "https://alikakaii194-rgb.github.io/Aksesha-bede/" },
    },
  });

  const { error: saveError } = await context.supabaseAdmin
    .from("telegram_settings")
    .upsert(
      {
        setting_key: setupKey,
        setting_value: {
          configured: true,
          webhook_updated: webhookUpdated ||
            markerValue?.webhook_updated === true,
          default_menu_restored: false,
          miniapp_menu_configured: true,
          configured_at: new Date().toISOString(),
        },
      },
      { onConflict: "setting_key" },
    );
  if (saveError) {
    console.error("Telegram setup marker save failed:", saveError.message);
    return Response.json({ ok: false }, { status: 503 });
  }

  return Response.json({
    ok: true,
    status: alreadyConfigured ? "already_configured" : "configured",
    webhook_updated: webhookUpdated,
    miniapp_menu_updated: true,
    bot: `@${botName}`,
  });
}

export default {
  fetch: withSupabase(
    { auth: "none", cors: "disabled" },
    async (request, context) => {
      if (request.method !== "POST") {
        return new Response("Method not allowed", {
          status: 405,
          headers: { Allow: "POST" },
        });
      }
      return await setup(context);
    },
  ),
};
