-- Where the tickets go once the order is paid: the buyer's confirmed address, or null without one (RF31)
alter table customer_order add column ticket_email varchar(255);
