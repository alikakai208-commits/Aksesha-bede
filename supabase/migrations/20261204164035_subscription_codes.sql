create table public.subscription_codes (
    code_hash text primary key check (code_hash ~ '^\$2[aby]\$10\$[./A-Za-z0-9]{53}$'),
    created_at timestamptz not null default pg_catalog.clock_timestamp(),
    redeemed_at timestamptz
);

alter table public.subscription_codes enable row level security;

revoke all on table public.subscription_codes from public, anon, authenticated;
grant select, update on table public.subscription_codes to service_role;

create table public.subscription_code_attempts (
    source_hash text primary key check (source_hash ~ '^[0-9a-f]{64}$'),
    window_started_at timestamptz not null,
    attempt_count integer not null check (attempt_count > 0),
    last_seen_at timestamptz not null
);

create index subscription_code_attempts_last_seen_at_idx
    on public.subscription_code_attempts (last_seen_at);

alter table public.subscription_code_attempts enable row level security;

revoke all on table public.subscription_code_attempts from public, anon, authenticated;
grant select, insert, update, delete on table public.subscription_code_attempts to service_role;

-- Seed rows contain only salted bcrypt hashes; the plaintext codes stay out of this migration.
insert into public.subscription_codes (code_hash) values
    ('$2a$10$VJlq8bV1TziKyzGEC8Nk5uVApyfx5g.PcusU8x1uy/ATQwPyPz4eu'),
    ('$2a$10$NjTjGZGo4mWkv.EWK9s3e.lHNA4VeMwfikh1EIMx//zKDvJh6AJUy'),
    ('$2a$10$LVCIIe3oipCvicokkW39tuyUnYpOvuy7clO.BO.h37JskCLahneO6'),
    ('$2a$10$9J8lcJkjl7WDg2JQJujLR.BtDHvpLVU6pCbEMW0GH0upTbiRN8/x6'),
    ('$2a$10$ZV2QvTyvBF7K/bleZPAirebAH9t4SDdicJT7Q/j9cwUHHGTF47zzi'),
    ('$2a$10$8V0Elegk/3NImEowevIxHOQKMw/qqcFtIygY.eWAO6wJtS1ElqAAS'),
    ('$2a$10$tzirAm7V/2CJZWxnXxgkDenanDjl7OrrbbgYVnl5C9/X9mn2REWZO'),
    ('$2a$10$bhRxaOPqtzgqV0n5Td8Biuz9ifD0UCIOiJeWKpJDmjJb510GTV5uO'),
    ('$2a$10$EAi1NurWIFkw3aBMhaW8Cu3P4CFp/bu.fFWlSaBRIoPlXs886IN.e'),
    ('$2a$10$47fm2zq/pmgTf2z2qgvTjOXaNIvRRwMN.rDMm716oId5siYatg14K'),
    ('$2a$10$nLUj8p857EIfEKUFFR/uvO4Cq5TuhUa.bc1ttgmSVZMx7VylygLUK'),
    ('$2a$10$lV3NxkSzNIuq.681k0819uPbF9vwA6R4zOYuE8QtDfYzhqXpJFLqS'),
    ('$2a$10$IoHtyknGiiRwx1tPOGBc7e5h.XQmgu0CAWyTvQlJpJh0wLfZb/zr2'),
    ('$2a$10$qMlJ0AlZr/uWGr8do/iPruDmKOLtawpN8Mb/rLcdAgqvjj5us8D7m'),
    ('$2a$10$3gJ9mpR6m2fFeWGd6BL4hOm7Q9CO7Qx2o5r3a9E8mh/PnCHkuzXwa'),
    ('$2a$10$W3sqljDpkRJ78fdbc8BTd.QZg7u4mUKjlefyEmyYnqd/Cu2FbofFq'),
    ('$2a$10$5fnfooXqYouEX9sGiuqs6u9Vc8xCXNZfWMQHTtPKx5WMlvsoiywmW'),
    ('$2a$10$nwQPgG/8csDtKjwHy6sPMOeYiPi.48C0mGJwigiv22RLpleFc99O.'),
    ('$2a$10$HOGYXTgE.YQWgcC3op6jWepXDURqPlpsESK4tBhYJsCf1jXYRyqy6'),
    ('$2a$10$5u1ZeCTfNnTBff5Z2H0wq.YgQxXhwmHXNwwA/xs.HGemrnynjIAKq');

create function public.redeem_subscription_code(
    p_code text,
    p_source_hash text
)
returns text
language plpgsql
security invoker
set search_path = ''
as $$
declare
    v_now timestamptz := pg_catalog.clock_timestamp();
    v_window timestamptz := pg_catalog.date_trunc('minute', v_now);
    v_attempt_count integer;
begin
    if p_code is null
        or p_source_hash is null
        or p_code !~ '^xs[a-z0-9]{6}$'
        or p_source_hash !~ '^[0-9a-f]{64}$'
    then
        return 'invalid_request';
    end if;

    insert into public.subscription_code_attempts as attempts (
        source_hash,
        window_started_at,
        attempt_count,
        last_seen_at
    )
    values (p_source_hash, v_window, 1, v_now)
    on conflict (source_hash) do update
    set window_started_at = case
            when attempts.window_started_at < v_window then v_window
            else attempts.window_started_at
        end,
        attempt_count = case
            when attempts.window_started_at < v_window then 1
            else attempts.attempt_count + 1
        end,
        last_seen_at = v_now
    returning attempt_count into v_attempt_count;

    if v_attempt_count = 1
        and pg_catalog.mod(pg_catalog.floor(extract(epoch from v_now))::bigint, 100) = 0
    then
        delete from public.subscription_code_attempts
        where source_hash in (
            select source_hash
            from public.subscription_code_attempts
            where last_seen_at < v_now - interval '1 day'
            order by last_seen_at
            limit 100
        );
    end if;

    if v_attempt_count > 10 then
        return 'rate_limited';
    end if;

    update public.subscription_codes
    set redeemed_at = v_now
    where extensions.crypt(p_code, code_hash) = code_hash
      and redeemed_at is null;

    if found then
        return 'activated';
    end if;

    return 'invalid';
end;
$$;

revoke all on function public.redeem_subscription_code(text, text) from public, anon, authenticated;
grant execute on function public.redeem_subscription_code(text, text) to service_role;