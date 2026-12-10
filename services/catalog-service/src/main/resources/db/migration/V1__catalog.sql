-- Catalog: venues with sectors and seats, events with a price per sector, and the outbox (docs/02-design.md §3.1, §6)

-- Accent-insensitive search in the showcase ("sao paulo" finds "São Paulo"); a trusted extension, the owner may add it
create extension if not exists unaccent;

create table venue (
    id           uuid primary key,
    organizer_id uuid         not null,
    name         varchar(120) not null,
    city         varchar(80)  not null,
    address      varchar(200) not null,
    created_at   timestamptz  not null
);

create index venue_organizer_idx on venue (organizer_id);

create table sector (
    id            uuid primary key,
    venue_id      uuid        not null references venue (id),
    name          varchar(60) not null,
    row_count     int         not null check (row_count > 0),
    seats_per_row int         not null check (seats_per_row > 0),
    position      int         not null,
    unique (venue_id, position)
);

create unique index sector_name_per_venue_idx on sector (venue_id, lower(name));

create table seat (
    id        uuid primary key,
    sector_id uuid       not null references sector (id),
    row_label varchar(3) not null,
    number    int        not null check (number > 0),
    unique (sector_id, row_label, number)
);

create table event (
    id                         uuid primary key,
    organizer_id               uuid          not null,
    venue_id                   uuid          not null references venue (id),
    title                      varchar(120)  not null,
    description                varchar(2000),
    category                   varchar(20)   not null,
    starts_at                  timestamptz   not null,
    status                     varchar(20)   not null,
    max_seats_per_order        int           not null check (max_seats_per_order > 0),
    waiting_room_enabled       boolean       not null,
    admission_batch_size       int           not null check (admission_batch_size > 0),
    admission_interval_seconds int           not null check (admission_interval_seconds > 0),
    created_at                 timestamptz   not null,
    published_at               timestamptz,
    version                    bigint        not null
);

create index event_organizer_idx on event (organizer_id);
create index event_showcase_idx on event (starts_at) where status = 'PUBLISHED';

create table event_price (
    event_id  uuid          not null references event (id),
    sector_id uuid          not null references sector (id),
    price     numeric(8, 2) not null check (price > 0),
    primary key (event_id, sector_id)
);

-- Written in the same transaction as the change; the relay sends it to Kafka in sequence_number order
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
