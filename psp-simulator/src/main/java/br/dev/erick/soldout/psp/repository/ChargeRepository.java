package br.dev.erick.soldout.psp.repository;

import br.dev.erick.soldout.psp.model.Charge;
import br.dev.erick.soldout.psp.model.ChargeMethod;
import br.dev.erick.soldout.psp.model.ChargeStatus;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.function.Supplier;
import org.springframework.stereotype.Repository;

/** The bank keeps its charges in memory: a restart forgets them, which is fine for a simulator. */
@Repository
public class ChargeRepository {

    private final Map<UUID, Charge> charges = new ConcurrentHashMap<>();
    private final Map<String, UUID> chargeByIdempotencyKey = new ConcurrentHashMap<>();

    /** The charge created for this Idempotency-Key, or a new one: one charge per key, even when requests race. */
    public Charge saveOnce(String idempotencyKey, Supplier<Charge> newCharge) {
        UUID chargeId = chargeByIdempotencyKey.computeIfAbsent(idempotencyKey, key -> {
            Charge charge = newCharge.get();
            charges.put(charge.getId(), charge);
            return charge.getId();
        });
        return charges.get(chargeId);
    }

    public Optional<Charge> findById(UUID chargeId) {
        return Optional.ofNullable(charges.get(chargeId));
    }

    public List<Charge> findPending(ChargeMethod method) {
        return charges.values().stream()
                .filter(charge -> charge.getMethod() == method && charge.getStatus() == ChargeStatus.PENDING)
                .toList();
    }
}
