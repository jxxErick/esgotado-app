-- Orders, their items, the tickets and the key that signs them (docs/02-design.md §3.2, §7)

-- One order per hold (RF12); it expires with the hold
create table customer_order (
    id             uuid primary key,
    hold_id        uuid           not null unique references hold (id),
    event_id       uuid           not null references event_sale (id),
    customer_id    uuid           not null,
    status         varchar(20)    not null,
    payment_method varchar(10)    not null,
    total_amount   numeric(10, 2) not null,
    expires_at     timestamptz    not null,
    created_at     timestamptz    not null,
    updated_at     timestamptz    not null,
    confirmed_at   timestamptz,
    version        bigint         not null
);

create index customer_order_customer_idx on customer_order (customer_id, created_at desc);

-- The price of each seat as it was when the order was placed
create table order_item (
    id          uuid primary key,
    order_id    uuid          not null references customer_order (id),
    position    int           not null, -- order in the seat map
    seat_id     uuid          not null,
    sector_name varchar(60)   not null,
    row_label   varchar(3)    not null,
    number      int           not null,
    ticket_type varchar(10)   not null,
    unit_price  numeric(8, 2) not null,
    service_fee numeric(8, 2) not null,
    unique (order_id, position)
);

-- The code is what the QR carries: the claims and their Ed25519 signature (§7.4)
create table ticket (
    id              uuid primary key,
    order_id        uuid         not null references customer_order (id),
    event_id        uuid         not null references event_sale (id),
    customer_id     uuid         not null,
    seat_id         uuid         not null,
    sector_name     varchar(60)  not null,
    row_label       varchar(3)   not null,
    number          int          not null,
    ticket_type     varchar(10)  not null,
    code            varchar(400) not null,
    status          varchar(10)  not null,
    issued_at       timestamptz  not null,
    checked_in_at   timestamptz,
    checked_in_gate varchar(40),
    version         bigint       not null,
    -- The last line against selling a seat twice
    unique (event_id, seat_id)
);

create index ticket_customer_idx on ticket (customer_id, issued_at desc);
create index ticket_order_idx on ticket (order_id);

-- Created on the first start; the instances that start together all end up with the same key
create table signing_key (
    id          varchar(40) primary key,
    algorithm   varchar(20) not null,
    public_key  text        not null,
    private_key text        not null,
    created_at  timestamptz not null
);
