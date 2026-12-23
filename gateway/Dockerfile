# Build context: the repository root (the parent pom and the architecture rules come along)
FROM maven:3.9-eclipse-temurin-25 AS build
WORKDIR /src
# Every module pom, so the reactor resolves; only this app's sources
COPY pom.xml .
COPY architecture-rules/pom.xml architecture-rules/
COPY message-contracts/pom.xml message-contracts/
COPY services/catalog-service/pom.xml services/catalog-service/
COPY services/booking-service/pom.xml services/booking-service/
COPY services/payment-service/pom.xml services/payment-service/
COPY psp-simulator/pom.xml psp-simulator/
COPY gateway/pom.xml gateway/
COPY architecture-rules/src architecture-rules/src
COPY gateway/src gateway/src
RUN --mount=type=cache,target=/root/.m2 \
    mvn -B -q -pl gateway -am package \
        -Dmaven.test.skip=true -Djacoco.skip=true -Dspotless.check.skip=true \
    && cp gateway/target/gateway-*.jar /app.jar

# Runtime
FROM eclipse-temurin:25-jre
RUN apt-get update \
    && apt-get install -y --no-install-recommends curl \
    && rm -rf /var/lib/apt/lists/* \
    && useradd --create-home --uid 10001 app
USER app
WORKDIR /app
COPY --from=build /app.jar app.jar
# Half the container's memory for the heap: classes, compiled code and native buffers live outside it, and at 70%
# the gateway and booking passed their limit and swapped at the sale opening (docs/02-design.md §14). Two malloc
# arenas and a trim every 5 s give freed native memory back instead of keeping it
#
# A thread of its own accepts the connections: on the shared event loops, the burst of new connections from nginx
# at the sale opening waited behind the requests and overflowed the accept queue
ENV TZ=America/Sao_Paulo \
    MALLOC_ARENA_MAX=2 \
    JAVA_TOOL_OPTIONS="-XX:MaxRAMPercentage=50 -XX:TrimNativeHeapInterval=5000 -Dreactor.netty.ioSelectCount=1 -Duser.timezone=America/Sao_Paulo"
EXPOSE 8080
HEALTHCHECK --interval=10s --timeout=3s --start-period=60s --retries=6 \
  CMD curl -fsS http://localhost:8080/actuator/health/readiness | grep -q UP || exit 1
# Netty loads its native transport; allowing it up front keeps the JDK warning out of the log
ENTRYPOINT ["java", "--enable-native-access=ALL-UNNAMED", "-jar", "app.jar"]
