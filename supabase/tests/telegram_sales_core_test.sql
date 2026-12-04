BEGIN;
SELECT plan(41);

SELECT is(
    (SELECT pg_catalog.count(*)::integer FROM public.telegram_subscription_plans),
    3,
    'the catalog has the three approved plans'
);
SELECT is(
    (SELECT price_toman FROM public.telegram_subscription_plans WHERE plan_key = 'monthly'),
    299000::bigint,
    'monthly plan price is stored in toman'
);
SELECT is(
    (SELECT price_toman FROM public.telegram_subscription_plans WHERE plan_key = 'quarterly'),
    499000::bigint,
    'quarterly plan price is stored in toman'
);
SELECT is(
    (SELECT price_toman FROM public.telegram_subscription_plans WHERE plan_key = 'annual_full'),
    3900000::bigint,
    'annual full plan price is stored in toman'
);
SELECT is(
    (SELECT duration_months FROM public.telegram_subscription_plans WHERE plan_key = 'annual_full'),
    12::smallint,
    'annual full plan has a twelve-month term'
);
SELECT is(
    (SELECT features ->> 'database_full'
     FROM public.telegram_subscription_plans
     WHERE plan_key = 'annual_full'),
    'true',
    'annual full plan includes the full database'
);
SELECT is(
    (
        SELECT pg_catalog.count(*)::integer
        FROM pg_catalog.pg_class
        WHERE relnamespace = 'public'::regnamespace
          AND relname = ANY (ARRAY[
              'telegram_subscription_plans',
              'telegram_admins',
              'telegram_orders',
              'telegram_payment_submissions',
              'telegram_order_codes',
              'telegram_settings',
              'telegram_audit_log'
          ])
          AND relrowsecurity
    ),
    7,
    'row-level security is enabled on all sales tables'
);
SELECT ok(
    NOT has_table_privilege('anon', 'public.telegram_orders', 'SELECT'),
    'anonymous clients cannot read orders'
);
SELECT ok(
    NOT has_table_privilege('authenticated', 'public.telegram_payment_submissions', 'SELECT'),
    'authenticated clients cannot read payment submissions'
);
SELECT ok(
    NOT has_table_privilege('anon', 'public.telegram_settings', 'SELECT'),
    'anonymous clients cannot read private bot settings'
);
SELECT ok(
    has_table_privilege('service_role', 'public.telegram_orders', 'SELECT'),
    'the server role can read orders'
);
SELECT ok(
    has_table_privilege('service_role', 'public.subscription_codes', 'INSERT'),
    'the server role can insert newly issued codes'
);
SELECT ok(
    EXISTS (
        SELECT 1
        FROM pg_catalog.pg_indexes
        WHERE schemaname = 'public'
          AND indexname = 'telegram_orders_one_open_per_user_idx'
    ),
    'a user cannot have multiple open orders'
);
SELECT ok(
    EXISTS (
        SELECT 1
        FROM pg_catalog.pg_indexes
        WHERE schemaname = 'public'
          AND indexname = 'telegram_payment_transaction_reference_idx'
    ),
    'transaction references are unique'
);
INSERT INTO public.telegram_users (telegram_id, first_name)
VALUES (900000001, 'Test buyer'), (900000002, 'Second buyer');

SELECT is(
    public.create_telegram_order(900000001, 'monthly') ->> 'status',
    'created',
    'a buyer can create an order from an active plan'
);
SELECT is(
    public.create_telegram_order(900000001, 'quarterly') ->> 'status',
    'open_order_exists',
    'a buyer cannot create a second open order'
);
SELECT is(
    (
        SELECT pg_catalog.count(*)::integer
        FROM public.telegram_orders o
        JOIN public.telegram_users u ON u.id = o.telegram_user_id
        WHERE u.telegram_id = 900000001
    ),
    1,
    'a repeated order request does not create another order'
);
SELECT is(
    (
        SELECT amount_toman
        FROM public.telegram_orders o
        JOIN public.telegram_users u ON u.id = o.telegram_user_id
        WHERE u.telegram_id = 900000001
    ),
    299000::bigint,
    'order amount is copied from the server-side plan'
);
SELECT is(
    public.submit_telegram_payment(
        900000001,
        (
            SELECT o.id
            FROM public.telegram_orders o
            JOIN public.telegram_users u ON u.id = o.telegram_user_id
            WHERE u.telegram_id = 900000001
        ),
        'TX-LOCAL-TEST-1',
        null,
        null
    ),
    'submitted',
    'a transaction reference can be submitted for its own order'
);
SELECT is(
    public.create_telegram_order(900000002, 'monthly') ->> 'status',
    'created',
    'another buyer can create an independent order'
);
SELECT is(
    public.submit_telegram_payment(
        900000002,
        (
            SELECT o.id
            FROM public.telegram_orders o
            JOIN public.telegram_users u ON u.id = o.telegram_user_id
            WHERE u.telegram_id = 900000002
        ),
        'TX-LOCAL-TEST-1',
        null,
        null
    ),
    'duplicate_submission',
    'a transaction reference cannot be reused for another order'
);
SELECT is(
    (
        SELECT status
        FROM public.telegram_orders o
        JOIN public.telegram_users u ON u.id = o.telegram_user_id
        WHERE u.telegram_id = 900000002
    ),
    'awaiting_payment',
    'a duplicate payment reference does not advance the other order'
);
SELECT is(
    public.cancel_telegram_order(
        900000001,
        (
            SELECT o.id
            FROM public.telegram_orders o
            JOIN public.telegram_users u ON u.id = o.telegram_user_id
            WHERE u.telegram_id = 900000002
        )
    ),
    'order_not_cancellable',
    'a buyer cannot cancel another user’s order'
);
SELECT is(
    public.cancel_telegram_order(
        900000002,
        (
            SELECT o.id
            FROM public.telegram_orders o
            JOIN public.telegram_users u ON u.id = o.telegram_user_id
            WHERE u.telegram_id = 900000002
        )
    ),
    'cancelled',
    'a buyer can cancel their unpaid order'
);
SELECT is(
    (
        SELECT status
        FROM public.telegram_orders o
        JOIN public.telegram_users u ON u.id = o.telegram_user_id
        WHERE u.telegram_id = 900000002
    ),
    'cancelled',
    'cancellation frees the user to start a new order'
);
SELECT is(
    public.review_telegram_payment(
        900000999,
        (
            SELECT o.id
            FROM public.telegram_orders o
            JOIN public.telegram_users u ON u.id = o.telegram_user_id
            WHERE u.telegram_id = 900000001
        ),
        'approve',
        null
    ),
    'unauthorized',
    'a non-admin cannot approve a payment'
);
INSERT INTO public.telegram_admins (telegram_id) VALUES (900000999);
SELECT is(
    public.review_telegram_payment(
        900000999,
        (
            SELECT o.id
            FROM public.telegram_orders o
            JOIN public.telegram_users u ON u.id = o.telegram_user_id
            WHERE u.telegram_id = 900000001
        ),
        'approve',
        null
    ),
    'approved',
    'an active admin can approve a submitted payment'
);
SELECT is(
    public.review_telegram_payment(
        900000999,
        (
            SELECT o.id
            FROM public.telegram_orders o
            JOIN public.telegram_users u ON u.id = o.telegram_user_id
            WHERE u.telegram_id = 900000001
        ),
        'approve',
        null
    ),
    'already_approved',
    'repeated approval cannot approve the order twice'
);
SELECT is(
    public.prepare_telegram_order_code(
        900000998,
        (
            SELECT o.id
            FROM public.telegram_orders o
            JOIN public.telegram_users u ON u.id = o.telegram_user_id
            WHERE u.telegram_id = 900000001
        ),
        'xsabc123',
        'encrypted-test-code',
        'test-nonce'
    ) ->> 'status',
    'unauthorized',
    'a non-admin cannot issue a subscription code'
);
SELECT is(
    (
        SELECT pg_catalog.count(*)::integer
        FROM public.telegram_order_codes
    ),
    0,
    'unauthorized code issuance leaves no code record'
);
SELECT is(
    public.prepare_telegram_order_code(
        900000999,
        (
            SELECT o.id
            FROM public.telegram_orders o
            JOIN public.telegram_users u ON u.id = o.telegram_user_id
            WHERE u.telegram_id = 900000001
        ),
        'xsabc123',
        'encrypted-test-code',
        'test-nonce'
    ) ->> 'status',
    'pending_delivery',
    'an approved order can receive one pending code'
);
SELECT ok(
    EXISTS (
        SELECT 1
        FROM public.telegram_order_codes oc
        JOIN public.subscription_codes sc USING (code_hash)
        JOIN public.telegram_orders o ON o.id = oc.order_id
        JOIN public.telegram_users u ON u.id = o.telegram_user_id
        WHERE u.telegram_id = 900000001
          AND extensions.crypt('xsabc123', oc.code_hash) = oc.code_hash
    ),
    'the issued code is bcrypt-hashed and linked to its order'
);
SELECT is(
    public.prepare_telegram_order_code(
        900000999,
        (
            SELECT o.id
            FROM public.telegram_orders o
            JOIN public.telegram_users u ON u.id = o.telegram_user_id
            WHERE u.telegram_id = 900000001
        ),
        'xsdef456',
        'replacement-test-code',
        'replacement-nonce'
    ) ->> 'encrypted_code',
    'encrypted-test-code',
    'a repeated issue request reuses the pending code payload'
);
SELECT ok(
    public.mark_telegram_order_code_delivered(
        900000999,
        (
            SELECT o.id
            FROM public.telegram_orders o
            JOIN public.telegram_users u ON u.id = o.telegram_user_id
            WHERE u.telegram_id = 900000001
        )
    ),
    'an active admin can mark code delivery complete'
);
SELECT is(
    (
        SELECT delivery_status
        FROM public.telegram_order_codes oc
        JOIN public.telegram_orders o ON o.id = oc.order_id
        JOIN public.telegram_users u ON u.id = o.telegram_user_id
        WHERE u.telegram_id = 900000001
    ),
    'delivered',
    'successful delivery is recorded'
);
SELECT ok(
    (
        SELECT encrypted_code IS NULL AND encryption_nonce IS NULL
        FROM public.telegram_order_codes oc
        JOIN public.telegram_orders o ON o.id = oc.order_id
        JOIN public.telegram_users u ON u.id = o.telegram_user_id
        WHERE u.telegram_id = 900000001
    ),
    'encrypted delivery material is cleared after delivery'
);
SELECT is(
    (
        SELECT status
        FROM public.telegram_orders o
        JOIN public.telegram_users u ON u.id = o.telegram_user_id
        WHERE u.telegram_id = 900000001
    ),
    'completed',
    'successful code delivery completes the order'
);
SELECT is(
    public.prepare_telegram_order_code(
        900000999,
        (
            SELECT o.id
            FROM public.telegram_orders o
            JOIN public.telegram_users u ON u.id = o.telegram_user_id
            WHERE u.telegram_id = 900000001
        ),
        'xsabc123',
        'encrypted-test-code',
        'test-nonce'
    ) ->> 'status',
    'already_delivered',
    'a delivered code cannot be issued again'
);
SELECT ok(
    has_function_privilege(
        'service_role',
        'public.create_telegram_order(bigint,text)',
        'EXECUTE'
    ),
    'only server-side code needs access to order creation'
);
SELECT ok(
    NOT has_function_privilege(
        'anon',
        'public.create_telegram_order(bigint,text)',
        'EXECUTE'
    ),
    'anonymous clients cannot call order creation'
);
SELECT ok(
    NOT has_function_privilege(
        'authenticated',
        'public.prepare_telegram_order_code(bigint,uuid,text,text,text)',
        'EXECUTE'
    ),
    'authenticated clients cannot issue codes'
);

SELECT * FROM finish();
ROLLBACK;
