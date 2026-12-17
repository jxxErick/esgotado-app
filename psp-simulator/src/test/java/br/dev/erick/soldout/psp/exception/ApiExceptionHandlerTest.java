package br.dev.erick.soldout.psp.exception;

import static org.hamcrest.Matchers.containsString;
import static org.hamcrest.Matchers.not;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import org.junit.jupiter.api.Test;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

class ApiExceptionHandlerTest {

    private final MockMvc mockMvc = MockMvcBuilders.standaloneSetup(new FailingController())
            .setControllerAdvice(new ApiExceptionHandler())
            .build();

    @Test
    void answersNotFoundInPortuguese() throws Exception {
        mockMvc.perform(get("/fail/not-found"))
                .andExpect(status().isNotFound())
                .andExpect(content().contentType(MediaType.APPLICATION_PROBLEM_JSON))
                .andExpect(jsonPath("$.type").value("urn:soldout:problem:not-found"))
                .andExpect(jsonPath("$.title").value("Não encontrado"))
                .andExpect(jsonPath("$.detail").value("Cobrança não encontrada."));
    }

    @Test
    void keepsTheTypeOfASpecificException() throws Exception {
        mockMvc.perform(get("/fail/charge-expired"))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.type").value("urn:soldout:problem:charge-expired"));
    }

    @Test
    void answersABrokenBusinessRuleWith422() throws Exception {
        mockMvc.perform(get("/fail/business-rule"))
                .andExpect(status().isUnprocessableContent())
                .andExpect(jsonPath("$.title").value("Não foi possível concluir"));
    }

    @Test
    void answersSomeoneElsesResourceWith403() throws Exception {
        mockMvc.perform(get("/fail/forbidden")).andExpect(status().isForbidden());
    }

    @Test
    void answersAnUnstableBankWith503() throws Exception {
        mockMvc.perform(get("/fail/bank-unavailable"))
                .andExpect(status().isServiceUnavailable())
                .andExpect(jsonPath("$.type").value("urn:soldout:problem:bank-unavailable"))
                .andExpect(jsonPath("$.title").value("Banco indisponível"));
    }

    @Test
    void listsTheInvalidFields() throws Exception {
        mockMvc.perform(post("/fail/validate")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.type").value("urn:soldout:problem:validation"))
                .andExpect(jsonPath("$.fields.name").exists());
    }

    @Test
    void translatesSpringsOwnErrors() throws Exception {
        mockMvc.perform(get("/fail/validate"))
                .andExpect(status().isMethodNotAllowed())
                .andExpect(jsonPath("$.title").value("Método não permitido"))
                .andExpect(jsonPath("$.type").value("urn:soldout:problem:method-not-allowed"));
    }

    @Test
    void hidesTheCauseOfAnUnexpectedError() throws Exception {
        mockMvc.perform(get("/fail/unexpected"))
                .andExpect(status().isInternalServerError())
                .andExpect(jsonPath("$.title").value("Erro inesperado"))
                .andExpect(jsonPath("$.detail", not(containsString("connection string"))));
    }

    @RestController
    @RequestMapping("/fail")
    static class FailingController {

        @GetMapping("/not-found")
        void notFound() {
            throw new NotFoundException("Cobrança não encontrada.");
        }

        @GetMapping("/charge-expired")
        void chargeExpired() {
            throw new ChargeExpiredException();
        }

        @GetMapping("/business-rule")
        void businessRule() {
            throw new BusinessRuleException("O estorno passa do valor pago.");
        }

        @GetMapping("/forbidden")
        void forbidden() {
            throw new ForbiddenException("Chave de API inválida.");
        }

        @GetMapping("/bank-unavailable")
        void bankUnavailable() {
            throw new BankUnavailableException("O banco está instável. Tente de novo em instantes.");
        }

        @PostMapping("/validate")
        void validate(@Valid @RequestBody NameRequest request) {}

        @GetMapping("/unexpected")
        void unexpected() {
            throw new IllegalStateException("bad connection string");
        }
    }

    record NameRequest(@NotBlank String name) {}

    static class ChargeExpiredException extends ConflictException {

        ChargeExpiredException() {
            super("A cobrança venceu.");
        }
    }
}
