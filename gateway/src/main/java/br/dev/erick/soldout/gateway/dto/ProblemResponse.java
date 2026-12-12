package br.dev.erick.soldout.gateway.dto;

import org.springframework.http.HttpStatusCode;

/** An RFC 9457 problem with the same shape the services answer: a stable type, and a title and detail in pt-BR. */
public record ProblemResponse(String type, String title, int status, String detail) {

    private static final String TYPE_PREFIX = "urn:soldout:problem:";

    public static ProblemResponse of(HttpStatusCode status, String type, String title, String detail) {
        return new ProblemResponse(TYPE_PREFIX + type, title, status.value(), detail);
    }
}
