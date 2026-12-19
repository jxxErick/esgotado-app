-- The coupon an order took one use of (docs/02-design.md §3.2); the use goes back if the order ends unpaid
alter table customer_order add column coupon_code varchar(20);

alter table customer_order
    add constraint customer_order_coupon_fk foreign key (event_id, coupon_code) references coupon (event_id, code);
