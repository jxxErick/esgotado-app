package br.dev.erick.soldout.booking.repository;

import java.time.Duration;
import java.util.List;
import java.util.UUID;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.data.redis.core.script.RedisScript;
import org.springframework.stereotype.Repository;

/**
 * The fast seat locks in Redis: one key per seat, valued with the hold id. The scripts run atomically in Redis, so
 * taking several seats is all or nothing without any lock in the application.
 */
@Repository
public class SeatLockRepository {

    private static final RedisScript<Long> LOCK_ALL = RedisScript.of("""
            for _, key in ipairs(KEYS) do
              if redis.call('EXISTS', key) == 1 then
                return 0
              end
            end
            for _, key in ipairs(KEYS) do
              redis.call('SET', key, ARGV[1], 'PX', ARGV[2])
            end
            return 1
            """, Long.class);

    /** Deletes only the keys this hold owns, never a lock someone else took after it expired. */
    private static final RedisScript<Long> UNLOCK_OWN = RedisScript.of("""
            local released = 0
            for _, key in ipairs(KEYS) do
              if redis.call('GET', key) == ARGV[1] then
                redis.call('DEL', key)
                released = released + 1
              end
            end
            return released
            """, Long.class);

    private final StringRedisTemplate redis;

    public SeatLockRepository(StringRedisTemplate redis) {
        this.redis = redis;
    }

    /** Locks every seat for the hold, or none if any is already locked. */
    public boolean lockAll(UUID eventId, List<UUID> seatIds, UUID holdId, Duration ttl) {
        String ttlMillis = String.valueOf(Math.max(1, ttl.toMillis()));
        Long locked = redis.execute(LOCK_ALL, keys(eventId, seatIds), holdId.toString(), ttlMillis);
        return Long.valueOf(1).equals(locked);
    }

    /** @return how many of the seats were locked by this hold and are now free */
    public long unlock(UUID eventId, List<UUID> seatIds, UUID holdId) {
        if (seatIds.isEmpty()) {
            return 0;
        }
        Long released = redis.execute(UNLOCK_OWN, keys(eventId, seatIds), holdId.toString());
        return released == null ? 0 : released;
    }

    public boolean isLocked(UUID eventId, UUID seatId) {
        return Boolean.TRUE.equals(redis.hasKey(key(eventId, seatId)));
    }

    /** The {eventId} hash tag keeps an event's seats in one slot, so the scripts also work on a Redis cluster. */
    private static String key(UUID eventId, UUID seatId) {
        return "seat-lock:{" + eventId + "}:" + seatId;
    }

    private static List<String> keys(UUID eventId, List<UUID> seatIds) {
        return seatIds.stream().map(seatId -> key(eventId, seatId)).toList();
    }
}
