package br.dev.erick.soldout.booking.repository;

import br.dev.erick.soldout.booking.model.SigningKey;
import java.time.Instant;
import java.util.Optional;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.Repository;

public interface SigningKeyRepository extends Repository<SigningKey, String> {

    Optional<SigningKey> findById(String id);

    /** Keeps the first key saved under this id: two instances starting together end up with the same pair. */
    @Modifying
    @Query(value = """
            insert into signing_key (id, algorithm, public_key, private_key, created_at)
            values (:id, :algorithm, :publicKey, :privateKey, :now)
            on conflict (id) do nothing
            """, nativeQuery = true)
    int insertIfAbsent(String id, String algorithm, String publicKey, String privateKey, Instant now);
}
