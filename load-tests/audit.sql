-- The sales audit (RNF01): every seat that went to two buyers, and every order or ticket that does not match its
-- seat, in every event of booking_db. No rows means no seat was held or sold twice.
--
-- Read-only and safe in the middle of a sale: an order, its hold, its seats and its tickets change in one
-- transaction, so whatever shows up here is a real problem, not a sale halfway through.
-- scripts/load-test.mjs runs it after each load test; SalesAuditQueryTest checks that each problem shows up.

with live_item as (
    -- An order owns its seats while it waits for the payment and once it is paid; an order that expired, was
    -- cancelled or refunded owns nothing, and its seats may already be someone else's
    select o.id as order_id, o.event_id, o.hold_id, o.status, i.seat_id
      from customer_order o
      join order_item i on i.order_id = o.id
     where o.status in ('PENDING_PAYMENT', 'CONFIRMED')
)

select 'assento em dois pedidos' as problem, event_id, seat_id,
       'pedidos ' || string_agg(order_id::text, ', ' order by order_id) as detail
  from live_item
 group by event_id, seat_id
having count(*) > 1

union all

-- A pending order keeps its seats held by its own hold; a paid one, sold to its own hold
select 'pedido com assento que não é dele', item.event_id, item.seat_id,
       'pedido ' || item.order_id || ' (' || item.status || '), assento '
           || coalesce(seat.status || ' pela reserva ' || coalesce(seat.hold_id::text, 'nenhuma'), 'inexistente')
  from live_item item
  left join event_seat seat on seat.event_id = item.event_id and seat.seat_id = item.seat_id
 where seat.hold_id is distinct from item.hold_id
    or seat.status is distinct from case item.status when 'CONFIRMED' then 'SOLD' else 'HELD' end

union all

-- The unique key of ticket already refuses this; the audit does not take it for granted
select 'ingresso em dobro', event_id, seat_id, 'ingressos ' || string_agg(id::text, ', ' order by id)
  from ticket
 group by event_id, seat_id
having count(*) > 1

union all

select 'ingresso de assento que não foi vendido para ele', t.event_id, t.seat_id,
       'ingresso ' || t.id || ', pedido ' || o.status || ', assento '
           || coalesce(seat.status || ' pela reserva ' || coalesce(seat.hold_id::text, 'nenhuma'), 'inexistente')
  from ticket t
  join customer_order o on o.id = t.order_id
  left join event_seat seat on seat.event_id = t.event_id and seat.seat_id = t.seat_id
 where o.status <> 'CONFIRMED'
    or seat.status is distinct from 'SOLD'
    or seat.hold_id is distinct from o.hold_id

union all

select 'assento vendido sem ingresso', seat.event_id, seat.seat_id,
       'reserva ' || coalesce(seat.hold_id::text, 'nenhuma')
  from event_seat seat
 where seat.status = 'SOLD'
   and not exists (select 1 from ticket t where t.event_id = seat.event_id and t.seat_id = seat.seat_id)

union all

-- A held seat belongs to a hold still running and a sold one to the hold that became an order; a free seat, to nobody
select 'assento preso a uma reserva que já acabou', seat.event_id, seat.seat_id,
       'assento ' || seat.status || ', reserva ' || coalesce(seat.hold_id || ' ' || coalesce(h.status, 'inexistente'), 'nenhuma')
  from event_seat seat
  left join hold h on h.id = seat.hold_id
 where (seat.status = 'HELD' and h.status is distinct from 'ACTIVE')
    or (seat.status = 'SOLD' and h.status is distinct from 'CONVERTED')
    or (seat.status = 'AVAILABLE' and seat.hold_id is not null)

 order by 2, 1, 3;
