BEGIN;
SELECT plan(8);

SELECT ok(
    (
        SELECT relrowsecurity
        FROM pg_catalog.pg_class
        WHERE oid = 'public.telegram_photo_edit_requests'::regclass
    ),
    'row-level security is enabled on photo-edit requests'
);
SELECT ok(
    NOT has_table_privilege(
        'anon',
        'public.telegram_photo_edit_requests',
        'SELECT'
    ),
    'anonymous clients cannot read photo-edit requests'
);
SELECT ok(
    NOT has_table_privilege(
        'authenticated',
        'public.telegram_photo_edit_requests',
        'SELECT'
    ),
    'authenticated clients cannot read photo-edit requests'
);
SELECT ok(
    has_table_privilege(
        'service_role',
        'public.telegram_photo_edit_requests',
        'SELECT,INSERT,UPDATE'
    ),
    'the server role can manage photo-edit requests'
);
SELECT ok(
    EXISTS (
        SELECT 1
        FROM pg_catalog.pg_indexes
        WHERE schemaname = 'public'
          AND indexname = 'telegram_photo_edit_one_pending_per_user_idx'
    ),
    'each user can have only one unfinished photo-edit request'
);

SELECT lives_ok(
    $$
        DO $test$
        DECLARE
            v_user_id uuid;
            v_request_id uuid;
            v_cancelled_request_id uuid;
        BEGIN
            INSERT INTO public.telegram_users (telegram_id, first_name)
            VALUES (
                floor(pg_catalog.random() * 1000000000)::bigint + 8000000000,
                'Photo edit pgTAP fixture'
            )
            RETURNING id INTO v_user_id;

            INSERT INTO public.telegram_photo_edit_requests (
                telegram_user_id
            )
            VALUES (v_user_id)
            RETURNING id INTO v_request_id;

            UPDATE public.telegram_photo_edit_requests
            SET photo_file_id = 'test-photo-file-id',
                status = 'awaiting_description'
            WHERE id = v_request_id;

            UPDATE public.telegram_photo_edit_requests
            SET description = 'Add a soft studio background',
                status = 'submitted',
                submitted_at = pg_catalog.now()
            WHERE id = v_request_id;

            INSERT INTO public.telegram_photo_edit_requests (
                telegram_user_id
            )
            VALUES (v_user_id)
            RETURNING id INTO v_cancelled_request_id;

            UPDATE public.telegram_photo_edit_requests
            SET status = 'cancelled'
            WHERE id = v_cancelled_request_id;
        END
        $test$;
    $$,
    'a request can move from photo to description to submitted'
);
SELECT ok(
    EXISTS (
        SELECT 1
        FROM public.telegram_photo_edit_requests r
        JOIN public.telegram_users u ON u.id = r.telegram_user_id
        WHERE u.first_name = 'Photo edit pgTAP fixture'
          AND u.created_at >= transaction_timestamp()
          AND r.status = 'submitted'
          AND r.photo_file_id = 'test-photo-file-id'
          AND r.description = 'Add a soft studio background'
    ),
    'submitted requests retain the private photo reference and editing notes'
);
SELECT ok(
    EXISTS (
        SELECT 1
        FROM public.telegram_photo_edit_requests r
        JOIN public.telegram_users u ON u.id = r.telegram_user_id
        WHERE u.first_name = 'Photo edit pgTAP fixture'
          AND u.created_at >= transaction_timestamp()
          AND r.status = 'cancelled'
          AND r.photo_file_id IS NULL
    ),
    'a request can be cancelled before the customer sends a photo'
);

SELECT * FROM finish();
ROLLBACK;
