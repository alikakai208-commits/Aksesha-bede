import { withSupabase } from "npm:@supabase/server@1";
import { verifyTelegramWebAppData } from "../_shared/telegram_webapp_auth.ts";

type JsonRecord = Record<string, unknown>;

function isRecord(value: unknown): value is JsonRecord {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}

function errorResponse(status: number, message: string): Response {
  return Response.json({ error: message }, { status });
}

const handler = withSupabase(
  { auth: "publishable" },
  async (request, context) => {
    if (request.method !== "POST") {
      return errorResponse(405, "درخواست پشتیبانی نمی‌شود.");
    }

    const body = await request.text();
    if (body.length > 10_000) {
      return errorResponse(413, "درخواست بیش از اندازه بزرگ است.");
    }

    let payload: unknown;
    try {
      payload = JSON.parse(body);
    } catch {
      return errorResponse(400, "درخواست معتبر نیست.");
    }
    if (!isRecord(payload) || typeof payload.initData !== "string") {
      return errorResponse(400, "اطلاعات ورود تلگرام ارسال نشده است.");
    }

    const botToken = Deno.env.get("TELEGRAM_BOT_TOKEN");
    if (!botToken) {
      console.error("Telegram Mini App admin authentication is not configured.");
      return errorResponse(503, "سرویس مدیریت موقتاً در دسترس نیست.");
    }

    const telegramUser = await verifyTelegramWebAppData(payload.initData, botToken);
    if (!telegramUser) {
      return errorResponse(401, "ورود تلگرام معتبر یا تازه نیست؛ مینی‌اپ را دوباره باز کن.");
    }

    const { data: admin, error: adminError } = await context.supabaseAdmin
      .from("telegram_admins")
      .select("telegram_id")
      .eq("telegram_id", telegramUser.id)
      .eq("is_active", true)
      .maybeSingle();
    if (adminError) {
      console.error("Telegram admin lookup failed:", adminError.message);
      return errorResponse(503, "بررسی دسترسی مدیر انجام نشد.");
    }
    if (!admin) return errorResponse(403, "این بخش فقط برای مدیران مجاز است.");

    const action = payload.action;
    if (action === "summary") {
      const [users, orders, pending, plans, recentOrders] = await Promise.all([
        context.supabaseAdmin.from("telegram_users").select("id", {
          count: "exact",
          head: true,
        }),
        context.supabaseAdmin.from("telegram_orders").select("id", {
          count: "exact",
          head: true,
        }),
        context.supabaseAdmin.from("telegram_orders").select("id", {
          count: "exact",
          head: true,
        }).eq("status", "payment_submitted"),
        context.supabaseAdmin.from("telegram_subscription_plans").select("plan_key", {
          count: "exact",
          head: true,
        }).eq("is_active", true),
        context.supabaseAdmin.from("telegram_orders").select(
          "id,order_number,plan_title_snapshot,amount_toman,status,created_at",
        ).order("created_at", { ascending: false }).limit(8),
      ]);
      const failed = [users, orders, pending, plans, recentOrders].find((result) =>
        result.error
      );
      if (failed?.error) {
        console.error("Telegram admin dashboard query failed:", failed.error.message);
        return errorResponse(503, "اطلاعات داشبورد بارگذاری نشد.");
      }
      return Response.json({
        stats: {
          users: users.count ?? 0,
          orders: orders.count ?? 0,
          pendingPayments: pending.count ?? 0,
          activePlans: plans.count ?? 0,
        },
        recentOrders: recentOrders.data ?? [],
      });
    }

    if (action === "orders") {
      const { data, error } = await context.supabaseAdmin
        .from("telegram_orders")
        .select(
          "id,order_number,plan_title_snapshot,amount_toman,status,created_at,telegram_users!telegram_orders_telegram_user_id_fkey(telegram_id,username,first_name),telegram_payment_submissions(transaction_reference,customer_note,submitted_at)",
        )
        .order("created_at", { ascending: false })
        .limit(50);
      if (error) {
        console.error("Telegram admin order query failed:", error.message);
        return errorResponse(503, "فهرست سفارش‌ها بارگذاری نشد.");
      }
      return Response.json({ orders: data ?? [] });
    }

    if (action === "plans") {
      const { data, error } = await context.supabaseAdmin
        .from("telegram_subscription_plans")
        .select("plan_key,title,duration_months,price_toman,description,is_active,sort_order")
        .order("sort_order", { ascending: true })
        .limit(100);
      if (error) {
        console.error("Telegram admin plan query failed:", error.message);
        return errorResponse(503, "فهرست پلن‌ها بارگذاری نشد.");
      }
      return Response.json({ plans: data ?? [] });
    }

    if (action === "users") {
      const telegramId = Number(payload.telegramId);
      if (!Number.isSafeInteger(telegramId) || telegramId <= 0) {
        return errorResponse(400, "شناسه تلگرام معتبر نیست.");
      }
      const { data, error } = await context.supabaseAdmin
        .from("telegram_users")
        .select("telegram_id,username,first_name,last_name,is_blocked,created_at,last_seen_at")
        .eq("telegram_id", telegramId)
        .maybeSingle();
      if (error) {
        console.error("Telegram admin user lookup failed:", error.message);
        return errorResponse(503, "جست‌وجوی کاربر انجام نشد.");
      }
      return Response.json({ user: data });
    }

    return errorResponse(400, "عملیات درخواستی شناخته‌شده نیست.");
  },
);

export default {
  fetch(request: Request): Promise<Response> | Response {
    return handler(request);
  },
};
