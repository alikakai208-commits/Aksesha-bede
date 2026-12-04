create table public.telegram_users (
    id uuid primary key default gen_random_uuid(),
    telegram_id bigint not null unique check (telegram_id > 0),
    username text,
    first_name text,
    last_name text,
    referred_by uuid references public.telegram_users(id) on delete restrict,
    referral_code text not null unique
        default replace(gen_random_uuid()::text, '-', ''),
    is_blocked boolean not null default false,
    created_at timestamptz not null default now(),
    last_seen_at timestamptz not null default now()
);

create index telegram_users_referred_by_idx
    on public.telegram_users (referred_by)
    where referred_by is not null;

create table public.telegram_updates (
    update_id bigint primary key check (update_id >= 0),
    status text not null default 'processing'
        check (status in ('processing', 'completed', 'failed')),
    attempt_count integer not null default 1 check (attempt_count > 0),
    processing_started_at timestamptz not null default now(),
    processed_at timestamptz,
    received_at timestamptz not null default now()
);

alter table public.telegram_users enable row level security;
alter table public.telegram_updates enable row level security;

revoke all on table public.telegram_users from public, anon, authenticated;
revoke all on table public.telegram_updates from public, anon, authenticated;

grant select, insert, update on table public.telegram_users to service_role;
grant select, insert, update, delete on table public.telegram_updates to service_role;

create function public.claim_telegram_update(p_update_id bigint)
returns text
language sql
security invoker
set search_path = ''
as $$
    with claimed as (
        insert into public.telegram_updates as existing (update_id)
        values (p_update_id)
        on conflict (update_id) do update
        set status = 'processing',
            attempt_count = existing.attempt_count + 1,
            processing_started_at = pg_catalog.clock_timestamp(),
            processed_at = null
        where existing.status = 'failed'
           or (
               existing.status = 'processing'
               and existing.processing_started_at
                   < pg_catalog.clock_timestamp() - interval '2 minutes'
           )
        returning update_id
    )
    select case
        when exists (select 1 from claimed) then 'claimed'
        else (
            select status
            from public.telegram_updates
            where update_id = p_update_id
        )
    end;
$$;

create function public.complete_telegram_update(p_update_id bigint)
returns boolean
language sql
security invoker
set search_path = ''
as $$
    with completed as (
        update public.telegram_updates
        set status = 'completed',
            processed_at = pg_catalog.clock_timestamp()
        where update_id = p_update_id
          and status = 'processing'
        returning update_id
    )
    select exists (select 1 from completed);
$$;

create function public.fail_telegram_update(p_update_id bigint)
returns boolean
language sql
security invoker
set search_path = ''
as $$
    with failed as (
        update public.telegram_updates
        set status = 'failed'
        where update_id = p_update_id
          and status = 'processing'
        returning update_id
    )
    select exists (select 1 from failed);
$$;

revoke all on function public.claim_telegram_update(bigint) from public, anon, authenticated;
revoke all on function public.complete_telegram_update(bigint) from public, anon, authenticated;
revoke all on function public.fail_telegram_update(bigint) from public, anon, authenticated;
grant execute on function public.claim_telegram_update(bigint) to service_role;
grant execute on function public.complete_telegram_update(bigint) to service_role;
grant execute on function public.fail_telegram_update(bigint) to service_role;

create function public.attach_telegram_referrer(
    p_invitee_id uuid,
    p_referral_code text
)
returns boolean
language sql
security invoker
set search_path = ''
as $$
    with linked as (
        update public.telegram_users as invitee
        set referred_by = inviter.id
        from public.telegram_users as inviter
        where invitee.id = p_invitee_id
          and invitee.referred_by is null
          and inviter.referral_code = p_referral_code
          and inviter.id <> invitee.id
        returning invitee.id
    )
    select exists (select 1 from linked);
$$;

revoke all on function public.attach_telegram_referrer(uuid, text) from public, anon, authenticated;
grant execute on function public.attach_telegram_referrer(uuid, text) to service_role;