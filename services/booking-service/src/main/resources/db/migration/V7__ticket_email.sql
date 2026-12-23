-- The e-mail with the tickets of each paid order, in line until the mail server takes it (docs/02-design.md §7.7)
create table ticket_email (
    order_id        uuid primary key references customer_order (id),
    status          varchar(10) not null,
    attempts        int         not null,
    next_attempt_at timestamptz,
    traceparent     varchar(55),
    created_at      timestamptz not null,
    sent_at         timestamptz,
    version         bigint      not null
);

create index ticket_email_due_idx on ticket_email (next_attempt_at) where status = 'QUEUED';
