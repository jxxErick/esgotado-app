package br.dev.erick.soldout.psp.controller;

import br.dev.erick.soldout.psp.dto.ChaosRequest;
import br.dev.erick.soldout.psp.dto.ChaosResponse;
import br.dev.erick.soldout.psp.service.ChaosService;
import jakarta.validation.Valid;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * The bank's chaos mode (docs/02-design.md §8). The simulator has no login of its own: the gateway lets only an
 * admin reach this route, and nothing else reaches the simulator from outside the internal network.
 */
@RestController
@RequestMapping("/chaos")
public class ChaosController {

    private final ChaosService chaos;

    public ChaosController(ChaosService chaos) {
        this.chaos = chaos;
    }

    @GetMapping
    public ChaosResponse current() {
        return ChaosResponse.of(chaos.current());
    }

    @PutMapping
    public ChaosResponse change(@Valid @RequestBody ChaosRequest request) {
        return ChaosResponse.of(chaos.change(request.toSettings()));
    }
}
