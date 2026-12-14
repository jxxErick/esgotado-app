package br.dev.erick.soldout.booking.controller;

import br.dev.erick.soldout.booking.dto.WaitingRoomResponse;
import br.dev.erick.soldout.booking.service.WaitingRoomService;
import java.util.UUID;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/** The waiting room of an event with a virtual queue (RF24, RF25). */
@RestController
@RequestMapping("/waiting-room/{eventId}")
public class WaitingRoomController {

    private final WaitingRoomService waitingRoom;

    public WaitingRoomController(WaitingRoomService waitingRoom) {
        this.waitingRoom = waitingRoom;
    }

    /** Takes a place in line; joining again keeps it, and a customer already let in gets the pass again. */
    @PostMapping("/join")
    public WaitingRoomResponse join(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID eventId) {
        return waitingRoom.join(eventId, userId(jwt));
    }

    /** The place in line and the expected wait, or the pass. */
    @GetMapping
    public WaitingRoomResponse status(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID eventId) {
        return waitingRoom.status(eventId, userId(jwt));
    }

    private static UUID userId(Jwt jwt) {
        return UUID.fromString(jwt.getSubject());
    }
}
