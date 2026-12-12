-- Booking: the local copy of each sale, its seat inventory and the holds (docs/02-design.md §3.2, §5, §6)

-- What the catalog published; the id is the catalog's event id
create table event_sale (
    id                         uuid primary key,
    organizer_id               uuid         not null,
    title                      varchar(120) not null,
    venue_name                 varchar(120) not null,
    city                       varchar(80)  not null,
    starts_at                  timestamptz  not null,
    max_seats_per_order        int          not null,
    waiting_room_enabled       boolean      not null,
    admission_batch_size       int          not null,
    admission_interval_seconds int          not null
);

create table hold (
    id              uuid primary key,
    event_id        uuid         not null references event_sale (id),
    customer_id     uuid         not null,
    idempotency_key varchar(100) not null,
    status          varchar(20)  not null,
    expires_at      timestamptz  not null,
    created_at      timestamptz  not null,
    ended_at        timestamptz,
    version         bigint       not null,
    unique (customer_id, idempotency_key)
);

-- RF09: one active hold per customer per event, even with two booking instances racing
create unique index hold_one_active_per_customer_idx on hold (event_id, customer_id) where status = 'ACTIVE';
create index hold_due_idx on hold (expires_at) where status = 'ACTIVE';

-- One row per seat of the sale; the conditional UPDATE on status is what stops double selling (§5)
create table event_seat (
    id          uuid primary key,
    event_id    uuid          not null references event_sale (id),
    seat_id     uuid          not null,
    sector_id   uuid          not null,
    sector_name varchar(60)   not null,
    row_label   varchar(3)    not null,
    number      int           not null,
    price       numeric(8, 2) not null,
    position    int           not null, -- order in the seat map, as the catalog published it
    status      varchar(10)   not null,
    hold_id     uuid references hold (id),
    version     bigint        not null,
    updated_at  timestamptz   not null,
    unique (event_id, seat_id)
);

create index event_seat_map_idx on event_seat (event_id, position);
create index event_seat_hold_idx on event_seat (hold_id) where hold_id is not null;

-- Inbox: a message id seen here was already applied, so a repeat changes nothing
create table processed_message (
    message_id   uuid primary key,
    message_type varchar(100) not null,
    processed_at timestamptz  not null
);

-- Outbox, used from the orders on (Marco 3)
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
