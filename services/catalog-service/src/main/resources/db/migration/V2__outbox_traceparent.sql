-- The trace that wrote each message, so its delivery to Kafka joins it (docs/02-design.md §12)
alter table outbox_message add column traceparent varchar(55);
