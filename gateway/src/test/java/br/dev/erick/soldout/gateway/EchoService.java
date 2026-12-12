package br.dev.erick.soldout.gateway;

import static java.nio.charset.StandardCharsets.UTF_8;

import com.sun.net.httpserver.HttpExchange;
import com.sun.net.httpserver.HttpServer;
import java.io.IOException;
import java.io.OutputStream;
import java.io.UncheckedIOException;
import java.net.InetAddress;
import java.net.InetSocketAddress;
import java.net.URI;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.Executors;
import java.util.concurrent.TimeUnit;

/**
 * A stand-in for a service: answers with the method and path it received, says who it is in X-Echo-Service and hands
 * back the Authorization header it got in X-Echo-Authorization. A path ending in /stream answers server-sent events.
 */
final class EchoService {

    static final String SERVICE_HEADER = "X-Echo-Service";
    static final String AUTHORIZATION_HEADER = "X-Echo-Authorization";

    private final String name;
    private final HttpServer server;
    private volatile CountDownLatch streamGate = new CountDownLatch(0);

    private EchoService(String name) {
        this.name = name;
        try {
            server = HttpServer.create(new InetSocketAddress(InetAddress.getLoopbackAddress(), 0), 0);
        } catch (IOException exception) {
            throw new UncheckedIOException(exception);
        }
        server.createContext("/", this::answer);
        server.setExecutor(Executors.newCachedThreadPool(runnable -> {
            Thread thread = new Thread(runnable, "echo-" + name);
            thread.setDaemon(true);
            return thread;
        }));
        server.start();
    }

    static EchoService start(String name) {
        return new EchoService(name);
    }

    URI uri() {
        return URI.create("http://127.0.0.1:" + server.getAddress().getPort());
    }

    void stop() {
        server.stop(0);
    }

    /** A stream sends its first event at once and holds the second until the gate opens. */
    void holdStreamsUntil(CountDownLatch gate) {
        streamGate = gate;
    }

    private void answer(HttpExchange exchange) throws IOException {
        exchange.getResponseHeaders().set(SERVICE_HEADER, name);
        String authorization = exchange.getRequestHeaders().getFirst("Authorization");
        if (authorization != null) {
            exchange.getResponseHeaders().set(AUTHORIZATION_HEADER, authorization);
        }
        exchange.getRequestBody().readAllBytes();
        if (exchange.getRequestURI().getPath().endsWith("/stream")) {
            stream(exchange);
            return;
        }
        byte[] body = (exchange.getRequestMethod() + " " + exchange.getRequestURI()).getBytes(UTF_8);
        exchange.sendResponseHeaders(200, body.length);
        try (OutputStream out = exchange.getResponseBody()) {
            out.write(body);
        }
    }

    private void stream(HttpExchange exchange) throws IOException {
        exchange.getResponseHeaders().set("Content-Type", "text/event-stream");
        exchange.sendResponseHeaders(200, 0);
        try (OutputStream out = exchange.getResponseBody()) {
            out.write("event: seats-changed\ndata: first\n\n".getBytes(UTF_8));
            out.flush();
            awaitGate();
            out.write("event: seats-changed\ndata: second\n\n".getBytes(UTF_8));
        }
    }

    private void awaitGate() {
        try {
            streamGate.await(5, TimeUnit.SECONDS);
        } catch (InterruptedException exception) {
            Thread.currentThread().interrupt();
        }
    }
}
