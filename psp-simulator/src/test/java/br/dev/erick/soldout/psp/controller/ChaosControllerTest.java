package br.dev.erick.soldout.psp.controller;

import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import br.dev.erick.soldout.psp.model.ChaosSettings;
import br.dev.erick.soldout.psp.service.ChaosService;
import java.time.Duration;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.http.MediaType;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

@WebMvcTest(ChaosController.class)
class ChaosControllerTest {

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private ChaosService chaos;

    @Test
    void showsTheModeInUse() throws Exception {
        when(chaos.current()).thenReturn(ChaosSettings.declining(0.1));

        mockMvc.perform(get("/chaos"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.latencyMs").value(0))
                .andExpect(jsonPath("$.errorRate").value(0.0))
                .andExpect(jsonPath("$.duplicateWebhooks").value(false))
                .andExpect(jsonPath("$.webhookDelaySeconds").value(0))
                .andExpect(jsonPath("$.cardDeclineRate").value(0.1))
                .andExpect(jsonPath("$.active").value(true));
    }

    @Test
    void changesTheWholeModeAtOnce() throws Exception {
        ChaosSettings settings = new ChaosSettings(Duration.ofMillis(800), 0.3, true, Duration.ofSeconds(45), 0.2);
        when(chaos.change(settings)).thenReturn(settings);

        mockMvc.perform(put("/chaos").contentType(MediaType.APPLICATION_JSON).content("""
                        {"latencyMs": 800, "errorRate": 0.3, "duplicateWebhooks": true,
                         "webhookDelaySeconds": 45, "cardDeclineRate": 0.2}
                        """))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.latencyMs").value(800))
                .andExpect(jsonPath("$.webhookDelaySeconds").value(45))
                .andExpect(jsonPath("$.active").value(true));
        verify(chaos).change(settings);
    }

    @Test
    void refusesAShareAboveOneAndAMissingField() throws Exception {
        mockMvc.perform(put("/chaos").contentType(MediaType.APPLICATION_JSON).content("""
                        {"latencyMs": 800, "errorRate": 1.5, "webhookDelaySeconds": 45, "cardDeclineRate": 0.2}
                        """))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.type").value("urn:soldout:problem:validation"))
                .andExpect(jsonPath("$.fields.errorRate").exists())
                .andExpect(jsonPath("$.fields.duplicateWebhooks").exists());
        verifyNoInteractions(chaos);
    }

    @Test
    void refusesADelayLongerThanHalfAnHour() throws Exception {
        mockMvc.perform(put("/chaos").contentType(MediaType.APPLICATION_JSON).content("""
                        {"latencyMs": 0, "errorRate": 0, "duplicateWebhooks": false,
                         "webhookDelaySeconds": 1801, "cardDeclineRate": 0}
                        """))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.fields.webhookDelaySeconds").exists());
    }
}
