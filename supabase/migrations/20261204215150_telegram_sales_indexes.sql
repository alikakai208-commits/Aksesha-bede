create index telegram_orders_plan_key_idx
    on public.telegram_orders (plan_key);

create index telegram_payment_submissions_reviewed_by_idx
    on public.telegram_payment_submissions (reviewed_by_telegram_id)
    where reviewed_by_telegram_id is not null;