BEGIN;
SELECT plan(47);

SELECT ok(
    (
        SELECT pg_catalog.bool_and(c.relrowsecurity)
        FROM pg_catalog.pg_class c
        WHERE c.oid = ANY (ARRAY[
            'public.telegram_loyalty_rules'::regclass,
            'public.telegram_points_wallets'::regclass,
            'public.telegram_points_transactions'::regclass,
            'public.telegram_support_tickets'::regclass,
            'public.telegram_support_messages'::regclass
        ])
    ),
    'RLS is enabled on all loyalty and support tables'
);
SELECT ok(
    NOT has_table_privilege('anon', 'public.telegram_points_wallets', 'SELECT')
    AND NOT has_table_privilege('authenticated', 'public.telegram_support_messages', 'SELECT'),
    'public client roles cannot read loyalty or support data'
);
SELECT ok(
    has_table_privilege('service_role', 'public.telegram_points_wallets', 'SELECT,INSERT,UPDATE')
    AND has_table_privilege('service_role', 'public.telegram_points_transactions', 'SELECT,INSERT')
    AND NOT has_table_privilege('service_role', 'public.telegram_points_transactions', 'UPDATE')
    AND has_table_privilege('service_role', 'public.telegram_support_messages', 'SELECT,INSERT,UPDATE'),
    'server role can operate tables without update access to the immutable points ledger'
);
SELECT is(
    (SELECT welcome_points FROM public.telegram_loyalty_rules WHERE singleton),
    0,
    'welcome rewards are disabled until configured by an admin'
);
SELECT is(
    (SELECT referral_signup_points FROM public.telegram_loyalty_rules WHERE singleton),
    25,
    'each valid referral starts with a 25-point reward'
);

INSERT INTO public.telegram_users (telegram_id, first_name)
VALUES
    (910000001, 'Referrer'),
    (910000002, 'Invitee'),
    (910000003, 'Support customer'),
    (910000004, 'Existing customer'),
    (910000005, 'New customer');
INSERT INTO public.telegram_admins (telegram_id) VALUES (910000009);
SELECT is(
    public.update_telegram_loyalty_rules(910000009, 10, 25, 0),
    'updated',
    'an active admin can update loyalty rules'
);
SELECT is(
    public.update_telegram_loyalty_rules(910000008, 10, 5, 20),
    'unauthorized',
    'an unregistered user cannot update loyalty rules'
);
SELECT is(
    (
        SELECT pg_catalog.count(*)::integer FROM public.telegram_audit_log
        WHERE actor_telegram_id = 910000009
          AND event_type = 'loyalty.rules_updated'
    ),
    1,
    'loyalty rule changes are audited atomically'
);

SELECT is(
    public.ensure_telegram_points_wallet(910000005, true) ->> 'status',
    'ok',
    'wallet is initialized for a Telegram user'
);
SELECT is(
    public.ensure_telegram_points_wallet(910000005, false) ->> 'balance',
    '10',
    'the configured welcome reward is granted exactly once'
);
SELECT is(
    public.ensure_telegram_points_wallet(910000004, false) ->> 'balance',
    '0',
    'existing users do not receive a new-user welcome reward'
);
SELECT ok(
    public.grant_telegram_points(
        (SELECT id FROM public.telegram_users WHERE telegram_id = 910000004),
        10,
        'manual_adjustment',
        'test-seed:existing-customer',
        'Test points'
    ),
    'test cancellation points can be added to an existing customer'
);
SELECT is(
    public.create_telegram_order_with_points(910000004, 'monthly', true) ->> 'status',
    'created',
    'a customer can reserve points for a discounted order'
);
SELECT is(
    public.cancel_telegram_order(
        910000004,
        (
            SELECT o.id FROM public.telegram_orders o
            JOIN public.telegram_users u ON u.id = o.telegram_user_id
            WHERE u.telegram_id = 910000004
        )
    ),
    'cancelled',
    'cancelling an order releases its point reservation'
);
SELECT is(
    (
        SELECT w.balance
        FROM public.telegram_points_wallets w
        JOIN public.telegram_users u ON u.id = w.telegram_user_id
        WHERE u.telegram_id = 910000004
    ),
    10,
    'cancellation does not spend the customer’s points'
);
SELECT is(
    (
        SELECT pg_catalog.count(*)::integer
        FROM public.telegram_points_transactions t
        JOIN public.telegram_users u ON u.id = t.telegram_user_id
        WHERE u.telegram_id = 910000005
          AND t.transaction_type = 'welcome'
    ),
    1,
    'welcome reward has one ledger entry'
);
SELECT is(
    public.ensure_telegram_points_wallet(910000005, false) ->> 'balance',
    '10',
    'rechecking a wallet does not grant another welcome reward'
);
SELECT is(
    (
        SELECT pg_catalog.count(*)::integer
        FROM public.telegram_points_transactions t
        JOIN public.telegram_users u ON u.id = t.telegram_user_id
        WHERE u.telegram_id = 910000005
          AND t.transaction_type = 'welcome'
    ),
    1,
    'rechecking a wallet does not duplicate its ledger entry'
);
SELECT ok(
    public.attach_telegram_referrer(
        (SELECT id FROM public.telegram_users WHERE telegram_id = 910000002),
        (SELECT referral_code FROM public.telegram_users WHERE telegram_id = 910000001)
    ),
    'a valid referral is attached'
);
SELECT ok(
    NOT public.attach_telegram_referrer(
        (SELECT id FROM public.telegram_users WHERE telegram_id = 910000002),
        (SELECT referral_code FROM public.telegram_users WHERE telegram_id = 910000003)
    ),
    'an invitee cannot replace an existing referrer'
);
SELECT is(
    (
        SELECT w.balance
        FROM public.telegram_points_wallets w
        JOIN public.telegram_users u ON u.id = w.telegram_user_id
        WHERE u.telegram_id = 910000001
    ),
    25,
    'referrer signup reward is credited once'
);
SELECT ok(
    public.grant_telegram_points(
        (SELECT id FROM public.telegram_users WHERE telegram_id = 910000002),
        80,
        'manual_adjustment',
        'test-seed:invitee',
        'Test points'
    ),
    'test purchase points can be added to the invitee wallet'
);
SELECT is(
    public.create_telegram_order_with_points(910000002, 'monthly', true) ->> 'status',
    'created',
    'invited user can create a discounted purchase order'
);
SELECT is(
    (
        SELECT amount_toman FROM public.telegram_orders o
        JOIN public.telegram_users u ON u.id = o.telegram_user_id
        WHERE u.telegram_id = 910000002
    ),
    4000::bigint,
    'the server calculates the remaining payment after the points discount'
);
SELECT is(
    (
        SELECT points_used FROM public.telegram_orders o
        JOIN public.telegram_users u ON u.id = o.telegram_user_id
        WHERE u.telegram_id = 910000002
    ),
    59::integer,
    'redemption is capped so an order always has a positive payment amount'
);
SELECT is(
    (
        SELECT point_discount_toman FROM public.telegram_orders o
        JOIN public.telegram_users u ON u.id = o.telegram_user_id
        WHERE u.telegram_id = 910000002
    ),
    295000::bigint,
    'each redeemed point is worth exactly 5000 toman'
);
SELECT is(
    public.adjust_telegram_points(910000009, 910000002, -22, 'reserved points test'),
    'points_reserved',
    'admins cannot deduct points reserved for an open order'
);
SELECT is(
    (
        SELECT w.balance
        FROM public.telegram_points_wallets w
        JOIN public.telegram_users u ON u.id = w.telegram_user_id
        WHERE u.telegram_id = 910000002
    ),
    80,
    'points are reserved, not spent, while waiting for payment'
);
SELECT is(
    public.submit_telegram_payment(
        910000002,
        (
            SELECT o.id FROM public.telegram_orders o
            JOIN public.telegram_users u ON u.id = o.telegram_user_id
            WHERE u.telegram_id = 910000002
        ),
        'LOYALTY-TICKET-TEST',
        null,
        null
    ),
    'submitted',
    'purchase payment can be submitted'
);
SELECT is(
    public.review_telegram_payment(
        910000009,
        (
            SELECT o.id FROM public.telegram_orders o
            JOIN public.telegram_users u ON u.id = o.telegram_user_id
            WHERE u.telegram_id = 910000002
        ),
        'approve',
        null
    ),
    'approved',
    'admin approval grants first-purchase referral reward in the same transaction'
);
SELECT is(
    (
        SELECT w.balance
        FROM public.telegram_points_wallets w
        JOIN public.telegram_users u ON u.id = w.telegram_user_id
        WHERE u.telegram_id = 910000002
    ),
    21,
    'points are deducted atomically only after payment approval'
);
SELECT is(
    (
        SELECT w.lifetime_spent
        FROM public.telegram_points_wallets w
        JOIN public.telegram_users u ON u.id = w.telegram_user_id
        WHERE u.telegram_id = 910000002
    ),
    59::bigint,
    'the wallet records redeemed points as lifetime spending'
);
SELECT is(
    (
        SELECT pg_catalog.count(*)::integer
        FROM public.telegram_points_transactions t
        JOIN public.telegram_users u ON u.id = t.telegram_user_id
        WHERE u.telegram_id = 910000002
          AND t.transaction_type = 'purchase_redemption'
          AND t.amount = -59
    ),
    1,
    'redemption creates one immutable negative ledger entry'
);
SELECT is(
    (
        SELECT w.balance
        FROM public.telegram_points_wallets w
        JOIN public.telegram_users u ON u.id = w.telegram_user_id
        WHERE u.telegram_id = 910000001
    ),
    25,
    'first approved purchase adds its configured referral reward'
);
SELECT is(
    public.review_telegram_payment(
        910000009,
        (
            SELECT o.id FROM public.telegram_orders o
            JOIN public.telegram_users u ON u.id = o.telegram_user_id
            WHERE u.telegram_id = 910000002
        ),
        'approve',
        null
    ),
    'already_approved',
    'repeated approval cannot grant referral points again'
);
SELECT is(
    (
        SELECT w.balance
        FROM public.telegram_points_wallets w
        JOIN public.telegram_users u ON u.id = w.telegram_user_id
        WHERE u.telegram_id = 910000002
    ),
    21,
    'repeated approval does not consume points a second time'
);

SELECT is(
    public.open_telegram_support_ticket(910000003, 'app') ->> 'status',
    'opened',
    'a customer can open a categorized support ticket'
);
SELECT is(
    public.open_telegram_support_ticket(910000003, 'payment') ->> 'status',
    'already_open',
    'a customer cannot create a duplicate open ticket'
);
SELECT is(
    public.add_telegram_support_message(
        910000003,
        (
            SELECT t.id FROM public.telegram_support_tickets t
            JOIN public.telegram_users u ON u.id = t.telegram_user_id
            WHERE u.telegram_id = 910000003
        ),
        'The application does not open.',
        null,
        null,
        9100000001
    ),
    'submitted',
    'customer message is recorded on their ticket'
);
SELECT is(
    (
        SELECT status FROM public.telegram_support_tickets t
        JOIN public.telegram_users u ON u.id = t.telegram_user_id
        WHERE u.telegram_id = 910000003
    ),
    'awaiting_admin',
    'customer message moves the ticket to admin review'
);
SELECT is(
    public.reply_telegram_support_ticket(
        910000009,
        (
            SELECT t.id FROM public.telegram_support_tickets t
            JOIN public.telegram_users u ON u.id = t.telegram_user_id
            WHERE u.telegram_id = 910000003
        ),
        'Please reopen the app and try again.',
        '00000000-0000-4000-8000-000000000001'
    ) ->> 'status',
    'replied',
    'active admin can reply to a support ticket'
);
SELECT is(
    public.reply_telegram_support_ticket(
        910000009,
        (
            SELECT t.id FROM public.telegram_support_tickets t
            JOIN public.telegram_users u ON u.id = t.telegram_user_id
            WHERE u.telegram_id = 910000003
        ),
        'A changed retry must not replace the original reply.',
        '00000000-0000-4000-8000-000000000001'
    ) ->> 'body',
    'Please reopen the app and try again.',
    'an idempotent retry returns the saved reply body'
);
SELECT is(
    (
        SELECT pg_catalog.count(*)::integer
        FROM public.telegram_support_messages
        WHERE admin_request_id = '00000000-0000-4000-8000-000000000001'
    ),
    1,
    'an idempotent retry does not add a duplicate reply'
);
SELECT is(
    (
        SELECT status FROM public.telegram_support_tickets t
        JOIN public.telegram_users u ON u.id = t.telegram_user_id
        WHERE u.telegram_id = 910000003
    ),
    'awaiting_customer',
    'admin reply returns the ticket to the customer'
);
SELECT is(
    public.close_telegram_support_ticket(
        (
            SELECT t.id FROM public.telegram_support_tickets t
            JOIN public.telegram_users u ON u.id = t.telegram_user_id
            WHERE u.telegram_id = 910000003
        ),
        null,
        910000001
    ),
    'ticket_unavailable',
    'another customer cannot close this ticket'
);
SELECT is(
    public.close_telegram_support_ticket(
        (
            SELECT t.id FROM public.telegram_support_tickets t
            JOIN public.telegram_users u ON u.id = t.telegram_user_id
            WHERE u.telegram_id = 910000003
        ),
        null,
        910000003
    ),
    'closed',
    'ticket owner can close their own support ticket'
);
SELECT is(
    (
        SELECT status FROM public.telegram_support_tickets t
        JOIN public.telegram_users u ON u.id = t.telegram_user_id
        WHERE u.telegram_id = 910000003
    ),
    'closed',
    'closed ticket records its final status'
);

SELECT * FROM finish();
ROLLBACK;
