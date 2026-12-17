package br.dev.erick.soldout.booking.repository;

import br.dev.erick.soldout.booking.model.EventSale;
import br.dev.erick.soldout.booking.model.QueueSpot;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.data.redis.core.script.RedisScript;
import org.springframework.stereotype.Repository;

/**
 * The waiting rooms in Redis (docs/02-design.md §7.5). Each event has its line (a sorted set by order of arrival), the
 * customers let in (a sorted set by when their pass runs out), the arrival counter and the admission lock, which lives
 * one admission interval. Every method is a single script, so each step is atomic across the booking instances, and
 * the keys go away when the show starts, with the sale.
 */
@Repository
public class WaitingRoomRepository {

    /**
     * Where the customer stands; with join, it also takes the next place in line. A pass still valid wins; one that
     * ran out is dropped, and the customer is outside again. The arrival counter keeps the line in the order Redis saw
     * the customers, whatever instance or clock they came through.
     *
     * <p>KEYS: queue, admitted, arrivals, admission lock. ARGV: customer, now, keep-until (epoch ms) and join ("1").
     * Returns {position or 0, pass expiry (epoch ms) or 0, ms until the next batch may go}.
     */
    private static final RedisScript<List<Long>> SPOT = listScript("""
            local customer, now = ARGV[1], tonumber(ARGV[2])
            local passUntil = redis.call('ZSCORE', KEYS[2], customer)
            if passUntil then
              if tonumber(passUntil) > now then
                return {0, tonumber(passUntil), 0}
              end
              redis.call('ZREM', KEYS[2], customer)
            end
            local rank = redis.call('ZRANK', KEYS[1], customer)
            if not rank and ARGV[4] == '1' then
              redis.call('ZADD', KEYS[1], redis.call('INCR', KEYS[3]), customer)
              redis.call('PEXPIREAT', KEYS[1], ARGV[3])
              redis.call('PEXPIREAT', KEYS[3], ARGV[3])
              rank = redis.call('ZRANK', KEYS[1], customer)
            end
            local untilNext = math.max(redis.call('PTTL', KEYS[4]), 0)
            if not rank then
              return {0, 0, untilNext}
            end
            return {rank + 1, 0, untilNext}
            """);

    /**
     * Lets the first customers of the line in, unless the line is empty or the last batch went less than an interval
     * ago: the admission lock is created here and lives one interval, so whichever instance creates it is the only one
     * to admit. Passes that ran out leave the admitted set on the way.
     *
     * <p>KEYS: queue, admitted, admission lock. ARGV: batch size, interval (ms), now, pass expiry and keep-until (epoch
     * ms). Returns the customers let in.
     */
    private static final RedisScript<List<String>> ADMIT = listScript("""
            if redis.call('ZCARD', KEYS[1]) == 0 then
              return {}
            end
            if not redis.call('SET', KEYS[3], '1', 'NX', 'PX', ARGV[2]) then
              return {}
            end
            redis.call('ZREMRANGEBYSCORE', KEYS[2], '-inf', ARGV[3])
            local batch = redis.call('ZPOPMIN', KEYS[1], ARGV[1])
            local admitted = {}
            for i = 1, #batch, 2 do
              redis.call('ZADD', KEYS[2], ARGV[4], batch[i])
              admitted[#admitted + 1] = batch[i]
            end
            redis.call('PEXPIREAT', KEYS[2], ARGV[5])
            return admitted
            """);

    private final StringRedisTemplate redis;

    public WaitingRoomRepository(StringRedisTemplate redis) {
        this.redis = redis;
    }

    /** Takes the next place in line, unless the customer already has one or a pass still valid. */
    public QueueSpot join(EventSale sale, UUID customerId, Instant now) {
        return spot(sale.getId(), customerId, now, sale.getStartsAt(), true);
    }

    public QueueSpot spotOf(UUID eventId, UUID customerId, Instant now) {
        return spot(eventId, customerId, now, now, false);
    }

    /**
     * Lets the event's next batch in, if its interval has passed since the last one.
     *
     * @return the customers let in; empty when the line is empty or it is not time yet
     */
    public List<UUID> admitNextBatch(EventSale sale, Instant now, Instant passExpiresAt) {
        UUID eventId = sale.getId();
        Duration interval = Duration.ofSeconds(sale.getAdmissionIntervalSeconds());
        List<String> admitted = redis.execute(
                ADMIT,
                List.of(queue(eventId), admitted(eventId), admissionLock(eventId)),
                String.valueOf(sale.getAdmissionBatchSize()),
                String.valueOf(Math.max(1, interval.toMillis())),
                String.valueOf(now.toEpochMilli()),
                String.valueOf(passExpiresAt.toEpochMilli()),
                String.valueOf(sale.getStartsAt().toEpochMilli()));
        return admitted == null
                ? List.of()
                : admitted.stream().map(UUID::fromString).toList();
    }

    /** @return how many are in the event's line, not counting those let in */
    public long lineLength(UUID eventId) {
        Long length = redis.opsForZSet().zCard(queue(eventId));
        return length == null ? 0 : length;
    }

    private QueueSpot spot(UUID eventId, UUID customerId, Instant now, Instant keepUntil, boolean join) {
        List<Long> spot = redis.execute(
                SPOT,
                List.of(queue(eventId), admitted(eventId), arrivals(eventId), admissionLock(eventId)),
                customerId.toString(),
                String.valueOf(now.toEpochMilli()),
                String.valueOf(keepUntil.toEpochMilli()),
                join ? "1" : "0");
        long position = spot.get(0);
        long passExpiresAt = spot.get(1);
        Duration untilNextBatch = Duration.ofMillis(spot.get(2));
        if (passExpiresAt > 0) {
            return QueueSpot.admitted(Instant.ofEpochMilli(passExpiresAt));
        }
        return position > 0 ? QueueSpot.inLine(position, untilNextBatch) : QueueSpot.outside(untilNextBatch);
    }

    /** The {eventId} hash tag keeps an event's keys in one slot, so the scripts also work on a Redis cluster. */
    private static String key(UUID eventId, String part) {
        return "waiting-room:{" + eventId + "}:" + part;
    }

    private static String queue(UUID eventId) {
        return key(eventId, "queue");
    }

    private static String admitted(UUID eventId) {
        return key(eventId, "admitted");
    }

    private static String arrivals(UUID eventId) {
        return key(eventId, "arrivals");
    }

    private static String admissionLock(UUID eventId) {
        return key(eventId, "admission-lock");
    }

    /** Integer replies come back as Long and bulk strings as String; Spring only takes the raw List as result type. */
    @SuppressWarnings("unchecked")
    private static <T> RedisScript<List<T>> listScript(String source) {
        return (RedisScript<List<T>>) (RedisScript<?>) RedisScript.of(source, List.class);
    }
}
