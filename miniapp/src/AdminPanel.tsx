import { useCallback, useEffect, useState, type FormEvent } from 'react'
import {
  ArrowRight,
  ClipboardList,
  Crown,
  RefreshCw,
  Search,
  ShieldCheck,
  Users,
} from 'lucide-react'
import './AdminPanel.css'

type AdminStats = {
  users: number
  orders: number
  pendingPayments: number
  activePlans: number
}

type AdminOrder = {
  id: string
  order_number: number
  plan_title_snapshot: string
  amount_toman: number
  status: string
  created_at: string
}

type AdminPlan = {
  plan_key: string
  title: string
  duration_months: number
  price_toman: number
  description: string
  is_active: boolean
}

type AdminUser = {
  telegram_id: number
  username: string | null
  first_name: string | null
  last_name: string | null
  is_blocked: boolean
  created_at: string
  last_seen_at: string
}

type AdminTab = 'summary' | 'orders' | 'plans' | 'users'

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === 'object' && value !== null && !Array.isArray(value)
}

async function requestAdmin<T>(
  initData: string,
  action: string,
  telegramId?: string,
): Promise<T> {
  const projectUrl = import.meta.env.VITE_SUPABASE_URL
  const publishableKey = import.meta.env.VITE_SUPABASE_PUBLISHABLE_KEY
  if (!projectUrl || !publishableKey) {
    throw new Error('تنظیمات اتصال پنل مدیریت تکمیل نشده است.')
  }
  if (!initData) {
    throw new Error('برای ورود، پنل را از داخل مینی‌اپ تلگرام باز کن.')
  }

  const response = await fetch(`${projectUrl.replace(/\/+$/, '')}/functions/v1/admin-dashboard`, {
    method: 'POST',
    headers: {
      apikey: publishableKey,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({ initData, action, telegramId }),
  })
  const result: unknown = await response.json().catch(() => null)
  if (!response.ok) {
    const message = isRecord(result) && typeof result.error === 'string'
      ? result.error
      : 'دریافت اطلاعات مدیریت انجام نشد.'
    throw new Error(message)
  }
  if (!isRecord(result)) throw new Error('پاسخ سرویس مدیریت معتبر نیست.')
  return result as T
}

const numberFormat = new Intl.NumberFormat('fa-IR')
const orderStatus: Record<string, string> = {
  awaiting_payment: 'در انتظار پرداخت',
  payment_submitted: 'در انتظار بررسی',
  approved: 'تأییدشده',
  rejected: 'ردشده',
  completed: 'تکمیل‌شده',
  cancelled: 'لغوشده',
}

function formatDate(value: string): string {
  return new Intl.DateTimeFormat('fa-IR', { dateStyle: 'medium' }).format(new Date(value))
}

export default function AdminPanel({ initData }: { initData: string }) {
  const [tab, setTab] = useState<AdminTab>('summary')
  const [stats, setStats] = useState<AdminStats | null>(null)
  const [orders, setOrders] = useState<AdminOrder[]>([])
  const [plans, setPlans] = useState<AdminPlan[]>([])
  const [user, setUser] = useState<AdminUser | null>(null)
  const [telegramId, setTelegramId] = useState('')
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')

  const load = useCallback(async (target: AdminTab) => {
    try {
      if (target === 'summary') {
        const result = await requestAdmin<{ stats: AdminStats; recentOrders: AdminOrder[] }>(
          initData,
          'summary',
        )
        setStats(result.stats)
        setOrders(result.recentOrders)
      } else if (target === 'orders') {
        const result = await requestAdmin<{ orders: AdminOrder[] }>(initData, 'orders')
        setOrders(result.orders)
      } else if (target === 'plans') {
        const result = await requestAdmin<{ plans: AdminPlan[] }>(initData, 'plans')
        setPlans(result.plans)
      }
    } catch (loadError) {
      setError(loadError instanceof Error ? loadError.message : 'بارگذاری اطلاعات ناموفق بود.')
    } finally {
      setLoading(false)
    }
  }, [initData])

  useEffect(() => {
    if (tab === 'users') return
    let active = true
    const fetchTab = async () => {
      try {
        if (tab === 'summary') {
          const result = await requestAdmin<{ stats: AdminStats; recentOrders: AdminOrder[] }>(
            initData,
            'summary',
          )
          if (active) {
            setStats(result.stats)
            setOrders(result.recentOrders)
          }
        } else if (tab === 'orders') {
          const result = await requestAdmin<{ orders: AdminOrder[] }>(initData, 'orders')
          if (active) setOrders(result.orders)
        } else {
          const result = await requestAdmin<{ plans: AdminPlan[] }>(initData, 'plans')
          if (active) setPlans(result.plans)
        }
      } catch (loadError) {
        if (active) {
          setError(loadError instanceof Error ? loadError.message : 'بارگذاری اطلاعات ناموفق بود.')
        }
      } finally {
        if (active) setLoading(false)
      }
    }
    void fetchTab()
    return () => {
      active = false
    }
  }, [tab, initData])

  const searchUser = async (event: FormEvent<HTMLFormElement>) => {
    event.preventDefault()
    setLoading(true)
    setError('')
    setUser(null)
    try {
      const result = await requestAdmin<{ user: AdminUser | null }>(
        initData,
        'users',
        telegramId.trim(),
      )
      setUser(result.user)
      if (!result.user) setError('کاربری با این شناسه پیدا نشد.')
    } catch (searchError) {
      setError(searchError instanceof Error ? searchError.message : 'جست‌وجو انجام نشد.')
    } finally {
      setLoading(false)
    }
  }

  const tabs: { id: AdminTab; title: string; icon: typeof ClipboardList }[] = [
    { id: 'summary', title: 'نمای کلی', icon: ShieldCheck },
    { id: 'orders', title: 'سفارش‌ها', icon: ClipboardList },
    { id: 'plans', title: 'پلن‌ها', icon: Crown },
    { id: 'users', title: 'کاربران', icon: Users },
  ]

  return (
    <main className="admin-shell" dir="rtl">
      <header className="admin-header">
        <a className="admin-back" href={window.location.pathname} aria-label="بازگشت به صفحه اصلی">
          <ArrowRight size={18} />
        </a>
        <div>
          <span className="admin-eyebrow"><ShieldCheck size={14} /> دسترسی محدود</span>
          <h1>مدیریت عکسش بده</h1>
        </div>
        <button
          className="admin-refresh"
          type="button"
          onClick={() => {
            setError('')
            setLoading(true)
            void load(tab)
          }}
          aria-label="بارگذاری دوباره"
        >
          <RefreshCw size={17} />
        </button>
      </header>

      <nav className="admin-tabs" aria-label="بخش‌های مدیریت">
        {tabs.map(({ id, title, icon: Icon }) => (
          <button
            className={tab === id ? 'admin-tab is-active' : 'admin-tab'}
            key={id}
            type="button"
            aria-current={tab === id ? 'page' : undefined}
            onClick={() => {
              setError('')
              setUser(null)
              if (tab === id) {
                setLoading(true)
                void load(id)
              } else {
                setLoading(id !== 'users')
                setTab(id)
              }
            }}
          >
            <Icon size={16} />
            {title}
          </button>
        ))}
      </nav>

      {error && <p className="admin-message is-error" role="alert">{error}</p>}
      {loading && <p className="admin-message" role="status">در حال دریافت اطلاعات…</p>}

      {!loading && tab === 'summary' && stats && (
        <section className="admin-content" aria-label="آمار سامانه">
          <div className="admin-stat-grid">
            <article className="admin-stat"><Users size={18} /><span>کاربران</span><strong>{numberFormat.format(stats.users)}</strong></article>
            <article className="admin-stat"><ClipboardList size={18} /><span>کل سفارش‌ها</span><strong>{numberFormat.format(stats.orders)}</strong></article>
            <article className="admin-stat is-pending"><RefreshCw size={18} /><span>رسیدهای در انتظار</span><strong>{numberFormat.format(stats.pendingPayments)}</strong></article>
            <article className="admin-stat"><Crown size={18} /><span>پلن‌های فعال</span><strong>{numberFormat.format(stats.activePlans)}</strong></article>
          </div>
          <section className="admin-card">
            <h2>آخرین سفارش‌ها</h2>
            <OrderList orders={orders} />
          </section>
          <p className="admin-hint">برای تأیید یا رد رسید، از ابزار بررسی پرداخت در گفت‌وگوی مدیر با ربات استفاده کن.</p>
        </section>
      )}

      {!loading && tab === 'orders' && (
        <section className="admin-content admin-card">
          <h2>سفارش‌ها و پرداخت‌ها</h2>
          {orders.length ? <OrderList orders={orders} /> : <p className="admin-empty">هنوز سفارشی ثبت نشده است.</p>}
        </section>
      )}

      {!loading && tab === 'plans' && (
        <section className="admin-content admin-card">
          <h2>پلن‌های اشتراک</h2>
          <div className="admin-plan-list">
            {plans.map((plan) => (
              <article className="admin-plan" key={plan.plan_key}>
                <div>
                  <strong>{plan.title}</strong>
                  <span>{numberFormat.format(plan.duration_months)} ماه · {numberFormat.format(plan.price_toman)} تومان</span>
                  {plan.description && <small>{plan.description}</small>}
                </div>
                <span className={plan.is_active ? 'admin-badge is-active' : 'admin-badge'}>
                  {plan.is_active ? 'فعال' : 'غیرفعال'}
                </span>
              </article>
            ))}
            {!plans.length && <p className="admin-empty">پلنی برای نمایش وجود ندارد.</p>}
          </div>
          <p className="admin-hint">ویرایش قیمت و وضعیت پلن از پنل امن مدیریت تکمیل نشده است.</p>
        </section>
      )}

      {!loading && tab === 'users' && (
        <section className="admin-content admin-card">
          <h2>جست‌وجوی کاربر</h2>
          <form className="admin-search" onSubmit={searchUser}>
            <label htmlFor="admin-telegram-id">شناسه تلگرام</label>
            <div>
              <input
                id="admin-telegram-id"
                inputMode="numeric"
                pattern="[0-9]+"
                value={telegramId}
                onChange={(event) => setTelegramId(event.target.value)}
                placeholder="مثلاً 123456789"
                required
              />
              <button type="submit" disabled={!telegramId.trim() || loading} aria-label="جست‌وجو">
                <Search size={17} />
              </button>
            </div>
          </form>
          {user && (
            <article className="admin-user">
              <strong>{[user.first_name, user.last_name].filter(Boolean).join(' ') || 'بدون نام'}</strong>
              <span>شناسه: {numberFormat.format(user.telegram_id)}</span>
              {user.username && <span>نام کاربری: @{user.username}</span>}
              <span>عضویت: {formatDate(user.created_at)}</span>
              <span className={user.is_blocked ? 'admin-badge' : 'admin-badge is-active'}>
                {user.is_blocked ? 'مسدود' : 'فعال'}
              </span>
            </article>
          )}
        </section>
      )}
    </main>
  )
}

function OrderList({ orders }: { orders: AdminOrder[] }) {
  if (!orders.length) return <p className="admin-empty">هنوز سفارشی ثبت نشده است.</p>
  return (
    <div className="admin-order-list">
      {orders.map((order) => (
        <article className="admin-order" key={order.id}>
          <div className="admin-order-heading">
            <strong>سفارش {numberFormat.format(order.order_number)}</strong>
            <span className={`admin-badge status-${order.status}`}>
              {orderStatus[order.status] ?? order.status}
            </span>
          </div>
          <span>{order.plan_title_snapshot} · {numberFormat.format(order.amount_toman)} تومان</span>
          <time dateTime={order.created_at}>{formatDate(order.created_at)}</time>
        </article>
      ))}
    </div>
  )
}
