package br.dev.erick.soldout.gateway.exception;

import br.dev.erick.soldout.gateway.dto.ProblemResponse;
import java.net.ConnectException;
import java.net.NoRouteToHostException;
import java.net.UnknownHostException;
import java.util.concurrent.TimeoutException;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.webflux.error.ErrorWebExceptionHandler;
import org.springframework.core.annotation.Order;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.HttpStatusCode;
import org.springframework.http.MediaType;
import org.springframework.http.server.reactive.ServerHttpResponse;
import org.springframework.security.authentication.AuthenticationServiceException;
import org.springframework.stereotype.Component;
import org.springframework.web.server.ResponseStatusException;
import org.springframework.web.server.ServerWebExchange;
import reactor.core.publisher.Mono;
import tools.jackson.databind.json.JsonMapper;

/**
 * Problem details for what the gateway answers by itself: a missing or bad token, no route, too many requests, a
 * service that is down. What a service answers passes through untouched.
 */
@Component
@Order(-2)
public class ApiExceptionHandler implements ErrorWebExceptionHandler {

    public static final ProblemResponse UNAUTHENTICATED = ProblemResponse.of(
            HttpStatus.UNAUTHORIZED, "unauthenticated", "Não autenticado", "Entre na sua conta para continuar.");

    public static final ProblemResponse FORBIDDEN = ProblemResponse.of(
            HttpStatus.FORBIDDEN, "forbidden", "Acesso negado", "Sua conta não tem permissão para isso.");

    static final ProblemResponse NOT_FOUND =
            ProblemResponse.of(HttpStatus.NOT_FOUND, "not-found", "Não encontrado", "Esse endereço não existe.");

    static final ProblemResponse TOO_MANY_REQUESTS = ProblemResponse.of(
            HttpStatus.TOO_MANY_REQUESTS,
            "too-many-requests",
            "Muitas tentativas",
            "Você fez muitas tentativas seguidas. Espere um instante e tente de novo.");

    static final ProblemResponse SERVICE_UNAVAILABLE = ProblemResponse.of(
            HttpStatus.SERVICE_UNAVAILABLE,
            "service-unavailable",
            "Serviço indisponível",
            "O serviço está fora do ar agora. Tente de novo em instantes.");

    static final ProblemResponse GATEWAY_TIMEOUT = ProblemResponse.of(
            HttpStatus.GATEWAY_TIMEOUT,
            "gateway-timeout",
            "Serviço demorou demais",
            "O serviço demorou para responder. Tente de novo em instantes.");

    static final ProblemResponse UNEXPECTED = ProblemResponse.of(
            HttpStatus.INTERNAL_SERVER_ERROR,
            "unexpected",
            "Erro inesperado",
            "Algo deu errado do nosso lado. Tente de novo em instantes.");

    private static final Logger log = LoggerFactory.getLogger(ApiExceptionHandler.class);

    private final JsonMapper jsonMapper;

    public ApiExceptionHandler(JsonMapper jsonMapper) {
        this.jsonMapper = jsonMapper;
    }

    @Override
    public Mono<Void> handle(ServerWebExchange exchange, Throwable error) {
        if (exchange.getResponse().isCommitted()) {
            return Mono.error(error);
        }
        ProblemResponse problem = problemFor(error);
        if (error instanceof TooManyRequestsException limited) {
            exchange.getResponse()
                    .getHeaders()
                    .set(
                            HttpHeaders.RETRY_AFTER,
                            String.valueOf(limited.retryAfter().toSeconds()));
        }
        logged(exchange, problem, error);
        return write(exchange, problem);
    }

    /** Writes a problem as the whole response. The security handlers answer 401 and 403 through it too. */
    public Mono<Void> write(ServerWebExchange exchange, ProblemResponse problem) {
        ServerHttpResponse response = exchange.getResponse();
        response.setStatusCode(HttpStatusCode.valueOf(problem.status()));
        response.getHeaders().setContentType(MediaType.APPLICATION_PROBLEM_JSON);
        byte[] body = jsonMapper.writeValueAsBytes(problem);
        return response.writeWith(Mono.just(response.bufferFactory().wrap(body)));
    }

    private static ProblemResponse problemFor(Throwable error) {
        if (error instanceof TooManyRequestsException) {
            return TOO_MANY_REQUESTS;
        }
        if (error instanceof ResponseStatusException statusError) {
            HttpStatusCode status = statusError.getStatusCode();
            return switch (status.value()) {
                case 401 -> UNAUTHENTICATED;
                case 404 -> NOT_FOUND;
                // The load balancer answers 503 when no booking instance is up
                case 502, 503 -> SERVICE_UNAVAILABLE;
                case 504 -> GATEWAY_TIMEOUT;
                default ->
                    status.is4xxClientError()
                            ? ProblemResponse.of(
                                    status,
                                    "request-failed",
                                    "Não foi possível atender",
                                    "Não foi possível atender o pedido.")
                            : UNEXPECTED;
            };
        }
        // The service could not be reached, or Keycloak did not hand over its keys
        if (causedBy(error, ConnectException.class)
                || causedBy(error, UnknownHostException.class)
                || causedBy(error, NoRouteToHostException.class)
                || causedBy(error, AuthenticationServiceException.class)) {
            return SERVICE_UNAVAILABLE;
        }
        if (causedBy(error, TimeoutException.class)) {
            return GATEWAY_TIMEOUT;
        }
        return UNEXPECTED;
    }

    private static boolean causedBy(Throwable error, Class<? extends Throwable> type) {
        for (Throwable cause = error; cause != null; cause = cause.getCause()) {
            if (type.isInstance(cause)) {
                return true;
            }
        }
        return false;
    }

    private static void logged(ServerWebExchange exchange, ProblemResponse problem, Throwable error) {
        String request = exchange.getRequest().getMethod() + " "
                + exchange.getRequest().getPath().value();
        if (problem.status() == HttpStatus.INTERNAL_SERVER_ERROR.value()) {
            log.error("Unexpected error on {}", request, error);
        } else if (problem.status() >= 500) {
            log.warn("{} answered {}: {}", request, problem.status(), error.getMessage());
        } else {
            log.debug("{} answered {}: {}", request, problem.status(), error.getMessage());
        }
    }
}
