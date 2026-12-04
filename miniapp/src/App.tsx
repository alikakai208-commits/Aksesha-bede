import { useEffect, useState } from 'react'
import {
  ArrowUpLeft,
  Camera,
  Check,
  ChevronLeft,
  CircleHelp,
  Crown,
  Gift,
  Heart,
  MessageCircle,
  ShieldCheck,
  Sparkles,
  Star,
  Ticket,
  Users,
  WandSparkles,
} from 'lucide-react'
import './App.css'

type TelegramWebApp = {
  ready: () => void
  expand: () => void
  setHeaderColor?: (color: string) => void
  setBackgroundColor?: (color: string) => void
  openTelegramLink: (url: string) => void
  HapticFeedback?: {
    impactOccurred: (style: 'light' | 'medium' | 'heavy') => void
  }
}

declare global {
  interface Window {
    Telegram?: {
      WebApp?: TelegramWebApp
    }
  }
}

const BOT_URL = 'https://t.me/Axseshbot'

const benefits = [
  { icon: WandSparkles, title: 'استایل‌های متنوع', copy: 'ایده‌هایت را به تصویر تبدیل کن' },
  { icon: ShieldCheck, title: 'حریم خصوصی', copy: 'بدون ساخت حساب کاربری در اپ' },
  { icon: Sparkles, title: 'تجربهٔ ساده', copy: 'از انتخاب سبک تا خروجی، روان و سریع' },
]

const shortcuts = [
  { icon: Ticket, title: 'خرید و فعال‌سازی', note: 'پلن‌ها و ثبت سفارش', tone: 'pink', route: 'plans' },
  { icon: Camera, title: 'ویرایش تک‌عکس', note: 'اعلام هزینه برای عکس', tone: 'pink', route: 'edit' },
  { icon: Gift, title: 'هدیه و امتیاز', note: 'باشگاه مشتریان', tone: 'gold', route: 'club' },
  { icon: Users, title: 'دعوت دوستان', note: 'لینک اختصاصی دعوت', tone: 'violet', route: 'invite' },
  { icon: CircleHelp, title: 'پشتیبانی', note: 'راهنمای خرید و کد', tone: 'blue', route: 'guide' },
]

function App() {
  const [notice, setNotice] = useState(false)

  useEffect(() => {
    const telegram = window.Telegram?.WebApp
    telegram?.ready()
    telegram?.expand()
    telegram?.setHeaderColor?.('#100914')
    telegram?.setBackgroundColor?.('#100914')
  }, [])

  const openBot = (destination = 'menu') => {
    window.Telegram?.WebApp?.HapticFeedback?.impactOccurred('light')
    const url = `${BOT_URL}?start=${encodeURIComponent(destination)}`
    if (window.Telegram?.WebApp) {
      window.Telegram.WebApp.openTelegramLink(url)
      return
    }
    window.open(url, '_blank', 'noopener,noreferrer')
  }

  const selectShortcut = (destination: string) => {
    window.Telegram?.WebApp?.HapticFeedback?.impactOccurred('light')
    if (destination === 'club') {
      setNotice(true)
      return
    }
    openBot(destination)
  }

  return (
    <main className="app-shell" dir="rtl">
      <div className="ambient ambient-one" aria-hidden="true" />
      <div className="ambient ambient-two" aria-hidden="true" />

      <header className="topbar">
        <div className="brand-lockup">
          <div className="brand-mark" aria-hidden="true">
            <Camera size={21} strokeWidth={2.2} />
            <span />
          </div>
          <div>
            <p className="brand-name">عکسش بده</p>
            <p className="brand-caption">تصویرت، امضای تو</p>
          </div>
        </div>
        <button className="icon-button" type="button" aria-label="راهنما" onClick={() => openBot('guide')}>
          <MessageCircle size={19} />
        </button>
      </header>

      <section className="hero-card">
        <div className="hero-copy">
          <div className="eyebrow"><Sparkles size={14} /> استودیوی خلاقیت تو</div>
          <h1>
            یک تصویر تازه،
            <br />
            <span>یک حسِ تازه.</span>
          </h1>
          <p>
            استایل دلخواهت را انتخاب کن و عکس‌هایت را با تجربه‌ای ساده و خیال‌انگیز
            متفاوت بساز.
          </p>
          <button className="primary-button" type="button" onClick={() => openBot('plans')}>
            دیدن پلن‌ها
            <ArrowUpLeft size={17} />
          </button>
        </div>

        <div className="hero-art" aria-label="تصویرسازی انتزاعی دوربین و نورهای رنگی">
          <div className="orbit orbit-one" />
          <div className="orbit orbit-two" />
          <div className="hero-glass">
            <div className="lens lens-outer">
              <div className="lens lens-middle">
                <div className="lens-core" />
              </div>
            </div>
            <div className="glass-sparkle"><Sparkles size={19} /></div>
          </div>
          <div className="floating-tag"><Heart size={13} fill="currentColor" /> سبکِ خودت</div>
          <div className="floating-star"><Star size={15} fill="currentColor" /></div>
        </div>
        <div className="hero-index"><span /> تجربه‌ای برای سلیقهٔ تو</div>
      </section>

      <div className="preview-notice" role="status">
        <span className="notice-dot" />
        خرید و پیگیری سفارش از گفت‌وگوی خصوصی ربات
      </div>

      <section className="section-block">
        <div className="section-heading">
          <div>
            <p className="section-kicker">یک تجربهٔ کامل</p>
            <h2>از ایده تا تصویر</h2>
          </div>
          <span className="section-count">۰۱ — ۰۳</span>
        </div>

        <div className="benefit-grid">
          {benefits.map(({ icon: Icon, title, copy }, index) => (
            <article className="benefit-card" key={title} style={{ animationDelay: `${index * 80}ms` }}>
              <span className="benefit-icon"><Icon size={19} /></span>
              <h3>{title}</h3>
              <p>{copy}</p>
            </article>
          ))}
        </div>
      </section>

      <section className="membership-card">
        <div className="membership-copy">
          <div className="membership-label"><Crown size={15} /> دسترسی ویژه</div>
          <h2>خلاقیتت را<br />یک قدم جلوتر ببر</h2>
          <p>پلن‌ها و قیمت‌های به‌روز را ببین و سفارش را در گفت‌وگوی خصوصی ربات ثبت کن.</p>
          <button className="text-button" type="button" onClick={() => openBot('plans')}>
            دیدن پلن‌ها <ChevronLeft size={16} />
          </button>
        </div>
        <div className="membership-art" aria-hidden="true">
          <div className="membership-orb"><Crown size={30} /></div>
          <div className="membership-ring" />
          <Sparkles className="membership-spark" size={18} />
          <Star className="membership-star" size={14} fill="currentColor" />
        </div>
      </section>

      <section className="section-block shortcut-section">
        <div className="section-heading">
          <div>
            <p className="section-kicker">همه‌چیز سر جای خودش</p>
            <h2>از کجا شروع کنیم؟</h2>
          </div>
          <Heart className="heading-heart" size={18} />
        </div>
        <div className="shortcut-grid">
          {shortcuts.map(({ icon: Icon, title, note, tone, route }) => (
            <button
              className="shortcut-card"
              data-tone={tone}
              key={title}
              type="button"
              onClick={() => selectShortcut(route)}
            >
              <span className="shortcut-icon"><Icon size={19} /></span>
              <span className="shortcut-text">
                <strong>{title}</strong>
                <small>{note}</small>
              </span>
              <ChevronLeft className="shortcut-arrow" size={16} />
            </button>
          ))}
        </div>
      </section>

      <section className="trust-row" aria-label="ویژگی‌های سرویس">
        <span><Check size={14} /> فعال‌سازی یک‌بارمصرف</span>
        <span><ShieldCheck size={14} /> بدون حساب در اپ</span>
        <span><Heart size={14} /> طراحی برای تو</span>
      </section>

      <footer className="footer">
        <div className="footer-logo"><Camera size={17} /> عکسش بده</div>
        <span>ساخته‌شده برای لحظه‌های خاص تو</span>
      </footer>

      {notice && (
        <div className="notice-backdrop" role="presentation" onClick={() => setNotice(false)}>
          <section
            className="notice-sheet"
            role="dialog"
            aria-modal="true"
            aria-labelledby="notice-title"
            onClick={(event) => event.stopPropagation()}
          >
            <div className="sheet-handle" />
            <div className="sheet-icon"><Sparkles size={22} /></div>
            <h2 id="notice-title">این بخش در حال آماده‌سازی است</h2>
            <p>
              بخش امتیازها هنوز فعال نشده است. برای خرید اشتراک، پیگیری سفارش یا
              دیدن لینک دعوت، از گزینه‌های دیگر استفاده کن.
            </p>
            <button className="primary-button sheet-button" type="button" onClick={() => openBot('plans')}>
              دیدن پلن‌ها در ربات <ArrowUpLeft size={17} />
            </button>
            <button className="dismiss-button" type="button" onClick={() => setNotice(false)}>
              بستن
            </button>
          </section>
        </div>
      )}
    </main>
  )
}

export default App
