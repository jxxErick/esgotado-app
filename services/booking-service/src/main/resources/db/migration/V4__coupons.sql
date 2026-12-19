-- Discount coupons the organizer hands out for one event (docs/02-design.md §3.2)
create table coupon (
    id          uuid primary key,
    event_id    uuid        not null references event_sale (id),
    code        varchar(20) not null, -- in capitals, as the buyer's code is compared
    percent_off int         not null check (percent_off between 1 and 90),
    max_uses    int         not null check (max_uses > 0),
    used        int         not null default 0 check (used between 0 and max_uses),
    created_at  timestamptz not null,
    unique (event_id, code)
);
