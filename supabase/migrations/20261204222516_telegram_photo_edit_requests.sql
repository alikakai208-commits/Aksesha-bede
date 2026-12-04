create table public.telegram_photo_edit_requests (
    id uuid primary key default gen_random_uuid(),
    telegram_user_id uuid not null
        references public.telegram_users(id) on delete restrict,
    photo_file_id text,
    description text,
    status text not null default 'awaiting_photo'
        check (
            status in (
                'awaiting_photo',
                'awaiting_description',
                'submitted',
                'cancelled'
            )
        ),
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now(),
    submitted_at timestamptz,
    constraint telegram_photo_edit_photo_required
        check (
            status in ('awaiting_photo', 'cancelled')
            or photo_file_id is not null
        ),
    constraint telegram_photo_edit_description_required
        check (
            status <> 'submitted'
            or (
                description is not null
                and char_length(description) between 5 and 800
                and submitted_at is not null
            )
        ),
    constraint telegram_photo_edit_description_length
        check (
            description is null
            or char_length(description) between 5 and 800
        )
);

create unique index telegram_photo_edit_one_pending_per_user_idx
    on public.telegram_photo_edit_requests (telegram_user_id)
    where status in ('awaiting_photo', 'awaiting_description');

create index telegram_photo_edit_submitted_idx
    on public.telegram_photo_edit_requests (submitted_at desc)
    where status = 'submitted';

alter table public.telegram_photo_edit_requests enable row level security;

revoke all on table public.telegram_photo_edit_requests
    from public, anon, authenticated;
grant select, insert, update on table public.telegram_photo_edit_requests
    to service_role;
