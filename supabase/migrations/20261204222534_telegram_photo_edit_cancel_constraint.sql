alter table public.telegram_photo_edit_requests
    drop constraint telegram_photo_edit_photo_required;

alter table public.telegram_photo_edit_requests
    add constraint telegram_photo_edit_photo_required
    check (
        status in ('awaiting_photo', 'cancelled')
        or photo_file_id is not null
    );

