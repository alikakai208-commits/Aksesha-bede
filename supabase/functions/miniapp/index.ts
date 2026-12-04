import { type SupabaseContext, withSupabase } from "npm:@supabase/server@1";

const html = `<!doctype html>
<html lang="fa" dir="rtl">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
  <meta name="theme-color" content="#100914">
  <meta name="description" content="سامانهٔ رسمی خرید و مدیریت اشتراک عکسش بده">
  <title>عکسش بده | استودیوی خلاقیت تو</title>
  <script src="https://telegram.org/js/telegram-web-app.js"></script>
  <style>
    :root{color-scheme:dark;font-family:Tahoma,Arial,sans-serif;background:#100914;color:#fff4fb;font-synthesis:none}
    *{box-sizing:border-box}
    body{margin:0;min-height:100vh;background:radial-gradient(ellipse at 82% 7%,#63213e66,transparent 34%),radial-gradient(ellipse at 5% 55%,#5a319144,transparent 35%),#100914}
    button{font:inherit}
    .shell{width:min(100%,520px);margin:auto;padding:calc(18px + env(safe-area-inset-top)) 20px calc(28px + env(safe-area-inset-bottom))}
    .top{display:flex;align-items:center;justify-content:space-between;margin-bottom:22px}
    .brand{display:flex;align-items:center;gap:11px}.logo{width:43px;height:43px;display:grid;place-items:center;border:1px solid #ed8dc555;border-radius:15px;background:linear-gradient(145deg,#e4488c44,#995de244);font-size:23px}
    .brand strong{display:block;font-size:15px}.brand small{display:block;color:#b8a4b3;margin-top:4px;font-size:11px}
    .pill{border:1px solid #ffffff18;background:#ffffff09;color:#d6c3d1;border-radius:30px;padding:8px 11px;font-size:10px}
    .hero{position:relative;overflow:hidden;padding:25px 22px 21px;border:1px solid #ed8dc52c;border-radius:26px;background:linear-gradient(125deg,#39172ebd,#21152bdd 60%,#291b3cdd);box-shadow:0 20px 60px #0005}
    .hero:after{content:"✦";position:absolute;left:19px;top:17px;color:#ed9dd0;font-size:27px;opacity:.8}
    .eyebrow{display:inline-flex;gap:6px;align-items:center;color:#ffb6d7;font-size:11px}
    h1{font-size:28px;line-height:1.55;margin:13px 0 8px;letter-spacing:-.7px}h1 span{color:#ffa8cf}
    .hero p{max-width:330px;color:#cbb9c8;font-size:13px;line-height:2;margin:0 0 18px}
    .primary,.action{border:0;cursor:pointer;color:#fff;border-radius:14px;min-height:48px;padding:0 16px}
    .primary{display:flex;align-items:center;justify-content:center;gap:9px;width:100%;font-weight:700;background:linear-gradient(100deg,#e8478b,#a34ed0);box-shadow:0 8px 25px #d13c7650}
    .hint{display:flex;gap:8px;align-items:center;margin:15px 2px 23px;color:#baa9b7;font-size:11px}.dot{width:7px;height:7px;border-radius:50%;background:#79d6b1;box-shadow:0 0 12px #79d6b1}
    .heading{display:flex;align-items:end;justify-content:space-between;margin:0 2px 12px}.heading small{color:#c680ad;font-size:10px}.heading h2{font-size:17px;margin:5px 0 0}
    .grid{display:grid;grid-template-columns:1fr 1fr;gap:10px}
    .action{position:relative;display:flex;align-items:center;gap:11px;text-align:right;padding:13px 12px;border:1px solid #ffffff12;background:#ffffff08;transition:transform .16s,border-color .16s}
    .action:active{transform:scale(.97);border-color:#e879b777}
    .ico{width:37px;height:37px;flex:none;display:grid;place-items:center;border-radius:12px;background:#d7498c27;font-size:18px}
    .action:nth-child(2) .ico{background:#9e6be32c}.action:nth-child(3) .ico{background:#e5ad4a24}.action:nth-child(4) .ico{background:#52b9ce24}
    .action strong{display:block;font-size:12px}.action small{display:block;color:#b9a7b6;font-size:10px;margin-top:5px}
    .arrow{margin-right:auto;color:#9e8a9b;font-size:18px}
    .notice{margin-top:19px;padding:14px;border:1px solid #ffffff12;border-radius:16px;background:#ffffff06;color:#c3b0c0;font-size:11px;line-height:1.9}
    .notice b{color:#f5d6e8}.footer{display:flex;justify-content:center;margin-top:20px;color:#887887;font-size:10px}
    @media(min-width:480px){.shell{padding-top:28px}.hero{padding:29px 25px}.hero h1{font-size:32px}}
  </style>
</head>
<body>
  <main class="shell">
    <header class="top">
      <div class="brand"><div class="logo">📸</div><div><strong>عکسش بده</strong><small>تصویرت، امضای تو</small></div></div>
      <span class="pill">استودیوی خلاقیت تو</span>
    </header>
    <section class="hero">
      <div class="eyebrow">✦ تجربه‌ای برای سلیقهٔ تو</div>
      <h1>یک تصویر تازه،<br><span>یک حسِ تازه.</span></h1>
      <p>پلن‌ها و خدماتت را ببین؛ خرید و پیگیری سفارش به‌صورت خصوصی در ربات انجام می‌شود.</p>
      <button class="primary" data-route="plans">دیدن پلن‌های اشتراک <span>←</span></button>
    </section>
    <div class="hint"><span class="dot"></span> گفت‌وگوی خرید فقط بین تو و ربات نمایش داده می‌شود</div>
    <section>
      <div class="heading"><div><small>همه‌چیز سر جای خودش</small><h2>از کجا شروع کنیم؟</h2></div><span>✧</span></div>
      <div class="grid">
        <button class="action" data-route="plans"><span class="ico">✦</span><span><strong>خرید اشتراک</strong><small>پلن‌ها و ثبت سفارش</small></span><span class="arrow">‹</span></button>
        <button class="action" data-route="orders"><span class="ico">▤</span><span><strong>سفارش‌های من</strong><small>پیگیری وضعیت پرداخت</small></span><span class="arrow">‹</span></button>
        <button class="action" data-route="invite"><span class="ico">♧</span><span><strong>دعوت دوستان</strong><small>لینک اختصاصی دعوت</small></span><span class="arrow">‹</span></button>
        <button class="action" data-route="guide"><span class="ico">؟</span><span><strong>راهنما</strong><small>خرید و فعال‌سازی کد</small></span><span class="arrow">‹</span></button>
      </div>
    </section>
    <div class="notice"><b>کد فعال‌سازی یک‌بارمصرف است.</b><br>بعد از تأیید پرداخت، کد را در اپ وارد کن و در جای امن نگه دار؛ کد مصرف‌شده از ربات بازیابی نمی‌شود.</div>
    <footer class="footer">ساخته‌شده برای لحظه‌های خاص تو ♡</footer>
  </main>
  <script>
    const app = window.Telegram?.WebApp;
    app?.ready();
    app?.expand();
    app?.setHeaderColor?.("#100914");
    app?.setBackgroundColor?.("#100914");
    document.querySelectorAll("[data-route]").forEach((button) => {
      button.addEventListener("click", () => {
        const route = button.getAttribute("data-route");
        if (!route) return;
        app?.HapticFeedback?.impactOccurred("light");
        const url = "https://t.me/Axseshbot?start=" + encodeURIComponent(route);
        if (app) app.openTelegramLink(url);
        else window.open(url, "_blank", "noopener,noreferrer");
      });
    });
  </script>
</body>
</html>`;

const handler = withSupabase(
  { auth: "none", cors: "disabled" },
  async (request, context: SupabaseContext): Promise<Response> => {
    if (request.method !== "GET" && request.method !== "HEAD") {
      return new Response("Method not allowed", {
        status: 405,
        headers: { Allow: "GET, HEAD" },
      });
    }

    const bucketId = "telegram-miniapp";
    const { data: buckets, error: bucketsError } = await context.supabaseAdmin
      .storage.listBuckets();
    if (bucketsError) {
      console.error("Mini App storage bucket lookup failed:", bucketsError.message);
      return new Response("Mini App is temporarily unavailable.", {
        status: 503,
      });
    }

    if (!buckets.some((bucket) => bucket.id === bucketId)) {
      const { error: createError } = await context.supabaseAdmin.storage
        .createBucket(bucketId, {
          public: true,
          fileSizeLimit: 16_384,
          allowedMimeTypes: ["text/html"],
        });
      if (createError) {
        console.error("Mini App storage bucket creation failed:", createError.message);
        return new Response("Mini App is temporarily unavailable.", {
          status: 503,
        });
      }
    }

    const storage = context.supabaseAdmin.storage.from(bucketId);
    const { data: files, error: filesError } = await storage.list("", {
      limit: 10,
      search: "index.html",
    });
    if (filesError) {
      console.error("Mini App asset lookup failed:", filesError.message);
      return new Response("Mini App is temporarily unavailable.", {
        status: 503,
      });
    }

    if (!files.some((file) => file.name === "index.html")) {
      const { error: uploadError } = await storage.upload(
        "index.html",
        new Blob([html], { type: "text/html; charset=utf-8" }),
        {
          cacheControl: "300",
          contentType: "text/html; charset=utf-8",
          upsert: true,
        },
      );
      if (uploadError) {
        console.error("Mini App asset upload failed:", uploadError.message);
        return new Response("Mini App is temporarily unavailable.", {
          status: 503,
        });
      }
    }

    return Response.redirect(
      "https://alikakaii194-rgb.github.io/Aksesha-bede/",
      302,
    );
  },
);

export default { fetch: handler };
