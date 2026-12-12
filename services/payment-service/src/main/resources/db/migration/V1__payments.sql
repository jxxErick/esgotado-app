-- Payments: one per order, its refund, the webhooks already seen, and the messaging tables (docs/02-design.md §3.3)

create table payment (
    id              uuid primary key,
    order_id        uuid           not null unique,
    customer_id     uuid           not null,
    amount          numeric(10, 2) not null,
    method          varchar(10)    not null,
    status          varchar(20)    not null,
    psp_charge_id   varchar(64),
    pix_copy_paste  varchar(512),
    attempts        int            not null,
    next_attempt_at timestamptz,
    expires_at      timestamptz    not null,
    created_at      timestamptz    not null,
    updated_at      timestamptz    not null,
    approved_at     timestamptz,
    version         bigint         not null
);

-- The charges the bank has not taken yet, for the retry job
create index payment_charge_due_idx on payment (next_attempt_at) where status = 'PENDING';

-- A late payment goes back whole, once
create table refund (
    id              uuid primary key,
    payment_id      uuid           not null unique references payment (id),
    amount          numeric(10, 2) not null,
    status          varchar(20)    not null,
    reason          varchar(40)    not null,
    psp_refund_id   varchar(64),
    attempts        int            not null,
    next_attempt_at timestamptz,
    created_at      timestamptz    not null,
    completed_at    timestamptz,
    version         bigint         not null
);

create index refund_due_idx on refund (next_attempt_at) where status = 'REQUESTED' and psp_refund_id is null;

-- Each webhook event applies once, however many times the bank sends it (RF19)
create table webhook_receipt (
    event_id    uuid primary key,
    charge_id   varchar(64) not null,
    type        varchar(40) not null,
    received_at timestamptz not null
);

-- Inbox: a message id seen here was already applied, so a repeat changes nothing
create table processed_message (
    message_id   uuid primary key,
    message_type varchar(100) not null,
    processed_at timestamptz  not null
);

-- Outbox: the messages saved with the change that caused them; the relay sends them to Kafka
create table outbox_message (
    id              uuid primary key,
    sequence_number bigint generated always as identity,
    topic           varchar(100) not null,
    message_key     varchar(100) not null,
    message_type    varchar(100) not null,
    payload         text         not null,
    created_at      timestamptz  not null,
    published_at    timestamptz
);

create index outbox_message_pending_idx on outbox_message (sequence_number) where published_at is null;
create index outbox_message_published_idx on outbox_message (published_at) where published_at is not null;
