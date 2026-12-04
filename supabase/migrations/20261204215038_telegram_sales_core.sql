create table public.telegram_subscription_plans (
    plan_key text primary key check (plan_key ~ '^[a-z0-9_]{2,40}$'),
    title text not null check (char_length(title) between 2 and 120),
    duration_months smallint not null check (duration_months > 0),
    price_toman bigint not null check (price_toman > 0),
    description text not null default '',
    features jsonb not null default '{}'::jsonb
        check (pg_catalog.jsonb_typeof(features) = 'object'),
    is_active boolean not null default false,
    sort_order integer not null default 0,
    created_at timestamptz not null default pg_catalog.clock_timestamp(),
    updated_at timestamptz not null default pg_catalog.clock_timestamp()
);

insert into public.telegram_subscription_plans (
    plan_key,
    title,
    duration_months,
    price_toman,
    description,
    features,
    is_active,
    sort_order
)
values
    (
        'monthly',
        'اشتراک یک‌ماهه',
        1,
        299000,
        'دسترسی اشتراکی یک‌ماهه به امکانات اپلیکیشن.',
        '{"database_full": false, "custom_search": false, "custom_filters": false}'::jsonb,
        true,
        10
    ),
    (
        'quarterly',
        'اشتراک سه‌ماهه',
        3,
        499000,
        'دسترسی اشتراکی سه‌ماهه به امکانات اپلیکیشن.',
        '{"database_full": false, "custom_search": false, "custom_filters": false}'::jsonb,
        true,
        20
    ),
    (
        'annual_full',
        'اشتراک یک‌ساله + دیتابیس کامل',
        12,
        3900000,
        'اشتراک یک‌ساله به‌همراه دیتابیس کامل، جست‌وجو و فیلتر اختصاصی.',
        '{"database_full": true, "custom_search": true, "custom_filters": true}'::jsonb,
        true,
        30
    )
on conflict (plan_key) do nothing;

create table public.telegram_admins (
    telegram_id bigint primary key check (telegram_id > 0),
    is_active boolean not null default true,
    created_at timestamptz not null default pg_catalog.clock_timestamp()
);

create table public.telegram_orders (
    id uuid primary key default gen_random_uuid(),
    order_number bigint generated always as identity unique,
    telegram_user_id uuid not null
        references public.telegram_users(id) on delete restrict,
    plan_key text not null
        references public.telegram_subscription_plans(plan_key) on delete restrict,
    plan_title_snapshot text not null,
    duration_months_snapshot smallint not null check (duration_months_snapshot > 0),
    amount_toman bigint not null check (amount_toman > 0),
    status text not null default 'awaiting_payment'
        check (
            status in (
                'awaiting_payment',
                'payment_submitted',
                'approved',
                'rejected',
                'completed',
                'cancelled'
            )
        ),
    created_at timestamptz not null default pg_catalog.clock_timestamp(),
    updated_at timestamptz not null default pg_catalog.clock_timestamp()
);

create index telegram_orders_user_created_idx
    on public.telegram_orders (telegram_user_id, created_at desc);

create unique index telegram_orders_one_open_per_user_idx
    on public.telegram_orders (telegram_user_id)
    where status in ('awaiting_payment', 'payment_submitted', 'approved');

create table public.telegram_payment_submissions (
    id uuid primary key default gen_random_uuid(),
    order_id uuid not null unique
        references public.telegram_orders(id) on delete restrict,
    transaction_reference text
        check (
            transaction_reference is null
            or char_length(transaction_reference) between 1 and 120
        ),
    receipt_file_id text
        check (receipt_file_id is null or char_length(receipt_file_id) <= 512),
    customer_note text
        check (customer_note is null or char_length(customer_note) <= 1000),
    reviewed_by_telegram_id bigint
        references public.telegram_admins(telegram_id) on delete restrict,
    reviewed_at timestamptz,
    rejection_reason text
        check (rejection_reason is null or char_length(rejection_reason) <= 500),
    submitted_at timestamptz not null default pg_catalog.clock_timestamp(),
    check (
        transaction_reference is not null
        or receipt_file_id is not null
    ),
    check (
        (reviewed_by_telegram_id is null and reviewed_at is null)
        or (reviewed_by_telegram_id is not null and reviewed_at is not null)
    )
);

create unique index telegram_payment_transaction_reference_idx
    on public.telegram_payment_submissions (transaction_reference)
    where transaction_reference is not null;

create table public.telegram_order_codes (
    order_id uuid primary key
        references public.telegram_orders(id) on delete restrict,
    code_hash text not null unique
        references public.subscription_codes(code_hash) on delete restrict,
    delivery_status text not null default 'pending'
        check (delivery_status in ('pending', 'delivered')),
    encrypted_code text,
    encryption_nonce text,
    issued_at timestamptz not null default pg_catalog.clock_timestamp(),
    delivered_at timestamptz,
    check (
        (
            delivery_status = 'pending'
            and encrypted_code is not null
            and encryption_nonce is not null
            and delivered_at is null
        )
        or (
            delivery_status = 'delivered'
            and encrypted_code is null
            and encryption_nonce is null
            and delivered_at is not null
        )
    )
);

create table public.telegram_settings (
    setting_key text primary key
        check (setting_key ~ '^[a-z][a-z0-9_]{1,63}$'),
    setting_value jsonb not null
        check (pg_catalog.jsonb_typeof(setting_value) = 'object'),
    updated_at timestamptz not null default pg_catalog.clock_timestamp()
);

create table public.telegram_audit_log (
    id bigint generated always as identity primary key,
    actor_telegram_id bigint,
    order_id uuid references public.telegram_orders(id) on delete restrict,
    event_type text not null check (char_length(event_type) between 2 and 80),
    details jsonb not null default '{}'::jsonb
        check (pg_catalog.jsonb_typeof(details) = 'object'),
    created_at timestamptz not null default pg_catalog.clock_timestamp()
);

create index telegram_audit_log_order_created_idx
    on public.telegram_audit_log (order_id, created_at desc)
    where order_id is not null;

alter table public.telegram_subscription_plans enable row level security;
alter table public.telegram_admins enable row level security;
alter table public.telegram_orders enable row level security;
alter table public.telegram_payment_submissions enable row level security;
alter table public.telegram_order_codes enable row level security;
alter table public.telegram_settings enable row level security;
alter table public.telegram_audit_log enable row level security;

revoke all on table
    public.telegram_subscription_plans,
    public.telegram_admins,
    public.telegram_orders,
    public.telegram_payment_submissions,
    public.telegram_order_codes,
    public.telegram_settings,
    public.telegram_audit_log
from public, anon, authenticated;

grant select, insert, update on table
    public.telegram_subscription_plans,
    public.telegram_admins,
    public.telegram_orders,
    public.telegram_payment_submissions,
    public.telegram_order_codes,
    public.telegram_settings
to service_role;

grant select, insert on table public.telegram_audit_log to service_role;
grant insert on table public.subscription_codes to service_role;

grant usage, select on sequence
    public.telegram_orders_order_number_seq,
    public.telegram_audit_log_id_seq
to service_role;

create function public.create_telegram_order(
    p_telegram_id bigint,
    p_plan_key text
)
returns jsonb
language plpgsql
security invoker
set search_path = ''
as $$
declare
    v_user_id uuid;
    v_plan public.telegram_subscription_plans%rowtype;
    v_order public.telegram_orders%rowtype;
begin
    select id
    into v_user_id
    from public.telegram_users
    where telegram_id = p_telegram_id
      and not is_blocked;

    if v_user_id is null then
        return pg_catalog.jsonb_build_object('status', 'user_unavailable');
    end if;

    select *
    into v_plan
    from public.telegram_subscription_plans
    where plan_key = p_plan_key
      and is_active;

    if not found then
        return pg_catalog.jsonb_build_object('status', 'plan_unavailable');
    end if;

    begin
        insert into public.telegram_orders (
            telegram_user_id,
            plan_key,
            plan_title_snapshot,
            duration_months_snapshot,
            amount_toman
        )
        values (
            v_user_id,
            v_plan.plan_key,
            v_plan.title,
            v_plan.duration_months,
            v_plan.price_toman
        )
        returning * into v_order;
    exception
        when unique_violation then
            select *
            into v_order
            from public.telegram_orders
            where telegram_user_id = v_user_id
              and status in ('awaiting_payment', 'payment_submitted', 'approved')
            order by created_at desc
            limit 1;

            if not found then
                raise;
            end if;

            return pg_catalog.jsonb_build_object(
                'status', 'open_order_exists',
                'order_id', v_order.id,
                'order_number', v_order.order_number,
                'plan_title', v_order.plan_title_snapshot,
                'amount_toman', v_order.amount_toman,
                'order_status', v_order.status
            );
    end;

    insert into public.telegram_audit_log (
        order_id,
        event_type,
        details
    )
    values (
        v_order.id,
        'order.created',
        pg_catalog.jsonb_build_object(
            'plan_key', v_order.plan_key,
            'amount_toman', v_order.amount_toman
        )
    );

    return pg_catalog.jsonb_build_object(
        'status', 'created',
        'order_id', v_order.id,
        'order_number', v_order.order_number,
        'plan_title', v_order.plan_title_snapshot,
        'amount_toman', v_order.amount_toman,
        'order_status', v_order.status
    );
end;
$$;

create function public.submit_telegram_payment(
    p_telegram_id bigint,
    p_order_id uuid,
    p_transaction_reference text,
    p_receipt_file_id text,
    p_customer_note text
)
returns text
language plpgsql
security invoker
set search_path = ''
as $$
declare
    v_user_id uuid;
    v_order public.telegram_orders%rowtype;
    v_submission_id uuid;
    v_transaction_reference text := nullif(
        pg_catalog.btrim(p_transaction_reference),
        ''
    );
    v_receipt_file_id text := nullif(
        pg_catalog.btrim(p_receipt_file_id),
        ''
    );
    v_customer_note text := nullif(
        pg_catalog.btrim(p_customer_note),
        ''
    );
begin
    select id
    into v_user_id
    from public.telegram_users
    where telegram_id = p_telegram_id
      and not is_blocked;

    if v_user_id is null then
        return 'user_unavailable';
    end if;

    if v_transaction_reference is null and v_receipt_file_id is null then
        return 'payment_details_required';
    end if;

    select *
    into v_order
    from public.telegram_orders
    where id = p_order_id
      and telegram_user_id = v_user_id
    for update;

    if not found then
        return 'order_unavailable';
    end if;

    if v_order.status <> 'awaiting_payment' then
        return 'invalid_order_status';
    end if;

    insert into public.telegram_payment_submissions (
        order_id,
        transaction_reference,
        receipt_file_id,
        customer_note
    )
    values (
        p_order_id,
        v_transaction_reference,
        v_receipt_file_id,
        v_customer_note
    )
    on conflict do nothing
    returning id into v_submission_id;

    if v_submission_id is null then
        return 'duplicate_submission';
    end if;

    update public.telegram_orders
    set status = 'payment_submitted',
        updated_at = pg_catalog.clock_timestamp()
    where id = p_order_id;

    insert into public.telegram_audit_log (
        order_id,
        event_type,
        details
    )
    values (
        p_order_id,
        'payment.submitted',
        pg_catalog.jsonb_build_object(
            'has_transaction_reference', v_transaction_reference is not null,
            'has_receipt', v_receipt_file_id is not null
        )
    );

    return 'submitted';
end;
$$;

create function public.cancel_telegram_order(
    p_telegram_id bigint,
    p_order_id uuid
)
returns text
language plpgsql
security invoker
set search_path = ''
as $$
declare
    v_user_id uuid;
    v_order_status text;
begin
    select id
    into v_user_id
    from public.telegram_users
    where telegram_id = p_telegram_id
      and not is_blocked;

    if v_user_id is null then
        return 'user_unavailable';
    end if;

    update public.telegram_orders
    set status = 'cancelled',
        updated_at = pg_catalog.clock_timestamp()
    where id = p_order_id
      and telegram_user_id = v_user_id
      and status = 'awaiting_payment'
    returning status into v_order_status;

    if v_order_status is null then
        return 'order_not_cancellable';
    end if;

    insert into public.telegram_audit_log (
        order_id,
        event_type
    )
    values (p_order_id, 'order.cancelled');

    return 'cancelled';
end;
$$;

create function public.review_telegram_payment(
    p_admin_telegram_id bigint,
    p_order_id uuid,
    p_decision text,
    p_rejection_reason text default null
)
returns text
language plpgsql
security invoker
set search_path = ''
as $$
declare
    v_order public.telegram_orders%rowtype;
    v_rejection_reason text := nullif(
        pg_catalog.btrim(p_rejection_reason),
        ''
    );
begin
    if p_decision not in ('approve', 'reject') then
        return 'invalid_decision';
    end if;

    if not exists (
        select 1
        from public.telegram_admins
        where telegram_id = p_admin_telegram_id
          and is_active
    ) then
        return 'unauthorized';
    end if;

    if p_decision = 'reject'
       and (
           v_rejection_reason is null
           or pg_catalog.char_length(v_rejection_reason) > 500
       )
    then
        return 'rejection_reason_required';
    end if;

    select *
    into v_order
    from public.telegram_orders
    where id = p_order_id
    for update;

    if not found then
        return 'order_unavailable';
    end if;

    if p_decision = 'approve'
       and v_order.status in ('approved', 'completed')
    then
        return 'already_approved';
    end if;

    if p_decision = 'reject'
       and v_order.status = 'rejected'
    then
        return 'already_rejected';
    end if;

    if v_order.status <> 'payment_submitted' then
        return 'invalid_order_status';
    end if;

    update public.telegram_orders
    set status = case when p_decision = 'approve' then 'approved' else 'rejected' end,
        updated_at = pg_catalog.clock_timestamp()
    where id = p_order_id;

    update public.telegram_payment_submissions
    set reviewed_by_telegram_id = p_admin_telegram_id,
        reviewed_at = pg_catalog.clock_timestamp(),
        rejection_reason = case
            when p_decision = 'reject' then v_rejection_reason
            else null
        end
    where order_id = p_order_id;

    insert into public.telegram_audit_log (
        actor_telegram_id,
        order_id,
        event_type,
        details
    )
    values (
        p_admin_telegram_id,
        p_order_id,
        case when p_decision = 'approve'
            then 'payment.approved'
            else 'payment.rejected'
        end,
        pg_catalog.jsonb_build_object(
            'rejection_reason', v_rejection_reason
        )
    );

    return case when p_decision = 'approve' then 'approved' else 'rejected' end;
end;
$$;

create function public.prepare_telegram_order_code(
    p_admin_telegram_id bigint,
    p_order_id uuid,
    p_code text,
    p_encrypted_code text,
    p_encryption_nonce text
)
returns jsonb
language plpgsql
security invoker
set search_path = ''
as $$
declare
    v_order public.telegram_orders%rowtype;
    v_code public.telegram_order_codes%rowtype;
    v_code_hash text;
begin
    if not exists (
        select 1
        from public.telegram_admins
        where telegram_id = p_admin_telegram_id
          and is_active
    ) then
        return pg_catalog.jsonb_build_object('status', 'unauthorized');
    end if;

    if p_code is null
       or p_code !~ '^xs[a-z0-9]{6}$'
       or p_encrypted_code is null
       or pg_catalog.char_length(p_encrypted_code) > 512
       or p_encryption_nonce is null
       or pg_catalog.char_length(p_encryption_nonce) > 128
    then
        return pg_catalog.jsonb_build_object('status', 'invalid_code');
    end if;

    select *
    into v_order
    from public.telegram_orders
    where id = p_order_id
    for update;

    if not found then
        return pg_catalog.jsonb_build_object('status', 'order_unavailable');
    end if;

    if v_order.status not in ('approved', 'completed') then
        return pg_catalog.jsonb_build_object('status', 'payment_not_approved');
    end if;

    select *
    into v_code
    from public.telegram_order_codes
    where order_id = p_order_id
    for update;

    if found then
        if v_code.delivery_status = 'delivered' then
            return pg_catalog.jsonb_build_object('status', 'already_delivered');
        end if;

        return pg_catalog.jsonb_build_object(
            'status', 'pending_delivery',
            'encrypted_code', v_code.encrypted_code,
            'encryption_nonce', v_code.encryption_nonce
        );
    end if;

    v_code_hash := extensions.crypt(p_code, extensions.gen_salt('bf', 10));

    insert into public.subscription_codes (code_hash)
    values (v_code_hash);

    insert into public.telegram_order_codes (
        order_id,
        code_hash,
        encrypted_code,
        encryption_nonce
    )
    values (
        p_order_id,
        v_code_hash,
        p_encrypted_code,
        p_encryption_nonce
    )
    returning * into v_code;

    insert into public.telegram_audit_log (
        actor_telegram_id,
        order_id,
        event_type
    )
    values (
        p_admin_telegram_id,
        p_order_id,
        'subscription_code.issued'
    );

    return pg_catalog.jsonb_build_object(
        'status', 'pending_delivery',
        'encrypted_code', v_code.encrypted_code,
        'encryption_nonce', v_code.encryption_nonce
    );
end;
$$;

create function public.mark_telegram_order_code_delivered(
    p_admin_telegram_id bigint,
    p_order_id uuid
)
returns boolean
language plpgsql
security invoker
set search_path = ''
as $$
declare
    v_order_status text;
    v_updated_order_id uuid;
begin
    if not exists (
        select 1
        from public.telegram_admins
        where telegram_id = p_admin_telegram_id
          and is_active
    ) then
        return false;
    end if;

    select status
    into v_order_status
    from public.telegram_orders
    where id = p_order_id
    for update;

    if not found or v_order_status not in ('approved', 'completed') then
        return false;
    end if;

    update public.telegram_order_codes
    set delivery_status = 'delivered',
        encrypted_code = null,
        encryption_nonce = null,
        delivered_at = pg_catalog.clock_timestamp()
    where order_id = p_order_id
      and delivery_status = 'pending';

    if not found then
        return exists (
            select 1
            from public.telegram_order_codes
            where order_id = p_order_id
              and delivery_status = 'delivered'
        );
    end if;

    update public.telegram_orders
    set status = 'completed',
        updated_at = pg_catalog.clock_timestamp()
    where id = p_order_id
      and status = 'approved'
    returning id into v_updated_order_id;

    insert into public.telegram_audit_log (
        actor_telegram_id,
        order_id,
        event_type
    )
    values (
        p_admin_telegram_id,
        p_order_id,
        'subscription_code.delivered'
    );

    return v_updated_order_id is not null;
end;
$$;

revoke all on function public.create_telegram_order(bigint, text) from public, anon, authenticated;
revoke all on function public.submit_telegram_payment(bigint, uuid, text, text, text) from public, anon, authenticated;
revoke all on function public.cancel_telegram_order(bigint, uuid) from public, anon, authenticated;
revoke all on function public.review_telegram_payment(bigint, uuid, text, text) from public, anon, authenticated;
revoke all on function public.prepare_telegram_order_code(bigint, uuid, text, text, text) from public, anon, authenticated;
revoke all on function public.mark_telegram_order_code_delivered(bigint, uuid) from public, anon, authenticated;

grant execute on function public.create_telegram_order(bigint, text) to service_role;
grant execute on function public.submit_telegram_payment(bigint, uuid, text, text, text) to service_role;
grant execute on function public.cancel_telegram_order(bigint, uuid) to service_role;
grant execute on function public.review_telegram_payment(bigint, uuid, text, text) to service_role;
grant execute on function public.prepare_telegram_order_code(bigint, uuid, text, text, text) to service_role;
grant execute on function public.mark_telegram_order_code_delivered(bigint, uuid) to service_role;