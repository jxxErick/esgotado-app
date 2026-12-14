package br.dev.erick.soldout.booking.exception;

import java.net.URI;
import java.util.LinkedHashMap;
import java.util.Locale;
import java.util.Map;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.core.MethodParameter;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.dao.OptimisticLockingFailureException;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.HttpStatusCode;
import org.springframework.http.ProblemDetail;
import org.springframework.http.ResponseEntity;
import org.springframework.validation.method.ParameterErrors;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.bind.MissingRequestHeaderException;
import org.springframework.web.bind.ServletRequestBindingException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.context.request.WebRequest;
import org.springframework.web.method.annotation.HandlerMethodValidationException;
import org.springframework.web.servlet.mvc.method.annotation.ResponseEntityExceptionHandler;

/** RFC 9457 problem details: a stable type, and a title and detail in pt-BR. */
@RestControllerAdvice
public class ApiExceptionHandler extends ResponseEntityExceptionHandler {

    private static final Logger log = LoggerFactory.getLogger(ApiExceptionHandler.class);

    private static final String TYPE_PREFIX = "urn:soldout:problem:";

    /** Spring's own errors (unknown route, wrong method, unreadable body), told in pt-BR. */
    private static final Map<Integer, StandardProblem> STANDARD_PROBLEMS = Map.of(
            400, new StandardProblem("bad-request", "Dados inválidos", "Confira os dados enviados."),
            404, new StandardProblem("not-found", "Não encontrado", "Esse endereço não existe."),
            405,
                    new StandardProblem(
                            "method-not-allowed", "Método não permitido", "Esse método não é aceito neste endereço."),
            406,
                    new StandardProblem(
                            "not-acceptable", "Formato indisponível", "Esse formato de resposta não está disponível."),
            415, new StandardProblem("unsupported-media-type", "Formato não suportado", "Envie os dados em JSON."));

    private static final StandardProblem OTHER_PROBLEM =
            new StandardProblem("request-failed", "Não foi possível atender", "Não foi possível atender o pedido.");

    @ExceptionHandler(NotFoundException.class)
    ProblemDetail notFound(NotFoundException exception) {
        return problem(HttpStatus.NOT_FOUND, typeOf(exception), "Não encontrado", exception.getMessage());
    }

    @ExceptionHandler(ConflictException.class)
    ProblemDetail conflict(ConflictException exception) {
        return problem(HttpStatus.CONFLICT, typeOf(exception), "Conflito", exception.getMessage());
    }

    /** Carries the id of the hold the customer already has, so the screen can take them to it. */
    @ExceptionHandler(ActiveHoldException.class)
    ProblemDetail activeHold(ActiveHoldException exception) {
        ProblemDetail body = conflict(exception);
        body.setProperty("holdId", exception.getHoldId());
        return body;
    }

    @ExceptionHandler(BusinessRuleException.class)
    ProblemDetail businessRule(BusinessRuleException exception) {
        return problem(
                HttpStatus.UNPROCESSABLE_CONTENT,
                typeOf(exception),
                "Não foi possível concluir",
                exception.getMessage());
    }

    /** A hold without a valid pass of the line is a turn not yet come, not a lack of rights (RF26). */
    @ExceptionHandler(QueuePassException.class)
    ProblemDetail queuePass(QueuePassException exception) {
        return problem(HttpStatus.FORBIDDEN, typeOf(exception), "Fila virtual", exception.getMessage());
    }

    @ExceptionHandler(ForbiddenException.class)
    ProblemDetail forbidden(ForbiddenException exception) {
        return problem(HttpStatus.FORBIDDEN, typeOf(exception), "Acesso negado", exception.getMessage());
    }

    /** Two requests changed the same thing at once; the unique indexes and versions let only one through. */
    @ExceptionHandler({OptimisticLockingFailureException.class, DataIntegrityViolationException.class})
    ProblemDetail concurrentChange(RuntimeException exception) {
        log.warn("Concurrent change: {}", exception.getMessage());
        return problem(
                HttpStatus.CONFLICT,
                "concurrent-change",
                "Conflito",
                "Outra alteração chegou ao mesmo tempo. Recarregue e tente de novo.");
    }

    @ExceptionHandler(Exception.class)
    ProblemDetail unexpected(Exception exception) {
        log.error("Unexpected error", exception);
        return problem(
                HttpStatus.INTERNAL_SERVER_ERROR,
                "unexpected",
                "Erro inesperado",
                "Algo deu errado do nosso lado. Tente de novo em instantes.");
    }

    @Override
    protected ResponseEntity<Object> handleMethodArgumentNotValid(
            MethodArgumentNotValidException exception, HttpHeaders headers, HttpStatusCode status, WebRequest request) {
        Map<String, String> fields = new LinkedHashMap<>();
        exception
                .getBindingResult()
                .getFieldErrors()
                .forEach(error -> fields.putIfAbsent(error.getField(), String.valueOf(error.getDefaultMessage())));
        return ResponseEntity.badRequest().body(validationProblem(fields));
    }

    /**
     * A constraint on a header or query parameter turns on method validation, which also reports the body's errors
     * here: each one goes under its field, or under the header or parameter name.
     */
    @Override
    protected ResponseEntity<Object> handleHandlerMethodValidationException(
            HandlerMethodValidationException exception,
            HttpHeaders headers,
            HttpStatusCode status,
            WebRequest request) {
        Map<String, String> fields = new LinkedHashMap<>();
        exception.getParameterValidationResults().forEach(result -> {
            if (result instanceof ParameterErrors errors) {
                errors.getFieldErrors()
                        .forEach(error ->
                                fields.putIfAbsent(error.getField(), String.valueOf(error.getDefaultMessage())));
            } else {
                String name = parameterName(result.getMethodParameter());
                result.getResolvableErrors()
                        .forEach(error -> fields.putIfAbsent(name, String.valueOf(error.getDefaultMessage())));
            }
        });
        return ResponseEntity.badRequest().body(validationProblem(fields));
    }

    /** A missing Idempotency-Key says which header is missing, not just that something is wrong. */
    @Override
    protected ResponseEntity<Object> handleServletRequestBindingException(
            ServletRequestBindingException exception, HttpHeaders headers, HttpStatusCode status, WebRequest request) {
        if (exception instanceof MissingRequestHeaderException missingHeader) {
            ProblemDetail body = problem(
                    HttpStatus.BAD_REQUEST,
                    "missing-header",
                    "Dados inválidos",
                    "Envie o cabeçalho " + missingHeader.getHeaderName() + ".");
            return ResponseEntity.badRequest().body(body);
        }
        return super.handleServletRequestBindingException(exception, headers, status, request);
    }

    @Override
    protected ResponseEntity<Object> handleExceptionInternal(
            Exception exception, Object body, HttpHeaders headers, HttpStatusCode statusCode, WebRequest request) {
        StandardProblem standard = STANDARD_PROBLEMS.getOrDefault(statusCode.value(), OTHER_PROBLEM);
        ProblemDetail problem = ProblemDetail.forStatusAndDetail(statusCode, standard.detail());
        problem.setType(URI.create(TYPE_PREFIX + standard.type()));
        problem.setTitle(standard.title());
        return super.handleExceptionInternal(exception, problem, headers, statusCode, request);
    }

    private static ProblemDetail validationProblem(Map<String, String> fields) {
        ProblemDetail body =
                problem(HttpStatus.BAD_REQUEST, "validation", "Dados inválidos", "Confira os campos destacados.");
        body.setProperty("fields", fields);
        return body;
    }

    /** What the client sent: the header or query parameter name, not the Java one. */
    private static String parameterName(MethodParameter parameter) {
        RequestHeader header = parameter.getParameterAnnotation(RequestHeader.class);
        if (header != null && !header.value().isEmpty()) {
            return header.value();
        }
        RequestParam param = parameter.getParameterAnnotation(RequestParam.class);
        if (param != null && !param.value().isEmpty()) {
            return param.value();
        }
        return String.valueOf(parameter.getParameterName());
    }

    private static ProblemDetail problem(HttpStatus status, String type, String title, String detail) {
        ProblemDetail problem = ProblemDetail.forStatusAndDetail(status, detail);
        problem.setType(URI.create(TYPE_PREFIX + type));
        problem.setTitle(title);
        return problem;
    }

    /** NotFoundException becomes not-found, SeatUnavailableException becomes seat-unavailable. */
    private static String typeOf(RuntimeException exception) {
        String name = exception.getClass().getSimpleName().replaceFirst("Exception$", "");
        return name.replaceAll("([a-z0-9])([A-Z])", "$1-$2").toLowerCase(Locale.ROOT);
    }

    private record StandardProblem(String type, String title, String detail) {}
}
