-- The trace that wrote each message, so its delivery to Kafka joins it (docs/02-design.md §12)
alter table outbox_message add column traceparent varchar(55);

-- A charge retried by the job joins the trace of the order that asked for it
alter table payment add column traceparent varchar(55);
