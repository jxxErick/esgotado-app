package br.dev.erick.soldout.catalog.exception;

import java.net.URI;
import java.util.LinkedHashMap;
import java.util.Locale;
import java.util.Map;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.dao.OptimisticLockingFailureException;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.HttpStatusCode;
import org.springframework.http.ProblemDetail;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.context.request.WebRequest;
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

    @ExceptionHandler(BusinessRuleException.class)
    ProblemDetail businessRule(BusinessRuleException exception) {
        return problem(
                HttpStatus.UNPROCESSABLE_CONTENT,
                typeOf(exception),
                "Não foi possível concluir",
                exception.getMessage());
    }

    @ExceptionHandler(ForbiddenException.class)
    ProblemDetail forbidden(ForbiddenException exception) {
        return problem(HttpStatus.FORBIDDEN, typeOf(exception), "Acesso negado", exception.getMessage());
    }

    /** Two requests changed the same event at once; the one that lost reloads and tries again. */
    @ExceptionHandler(OptimisticLockingFailureException.class)
    ProblemDetail concurrentChange(OptimisticLockingFailureException exception) {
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
        ProblemDetail body =
                problem(HttpStatus.BAD_REQUEST, "validation", "Dados inválidos", "Confira os campos destacados.");
        body.setProperty("fields", fields);
        return ResponseEntity.badRequest().body(body);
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
