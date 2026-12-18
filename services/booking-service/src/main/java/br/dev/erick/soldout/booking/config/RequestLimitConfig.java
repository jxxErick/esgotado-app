package br.dev.erick.soldout.booking.config;

import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import java.io.IOException;
import java.time.Duration;
import java.util.concurrent.Semaphore;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicInteger;
import org.springframework.boot.web.servlet.FilterRegistrationBean;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.core.Ordered;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.web.filter.OncePerRequestFilter;

/**
 * Runs a fixed number of API requests at once in this instance and lets a fixed number wait (docs/02-design.md §14).
 * With virtual threads, Tomcat no longer stops at its 200 threads: at the sale opening each instance took about 2,500
 * requests at once, the heap filled and one instance froze for 47 s. Now the others wait at the door, in order of
 * arrival, before security and the database take memory for them. Waiting is not free: Tomcat has already given the
 * request its buffers, and the virtual thread keeps its stack, about 65 KB in all. The gateway sends a slower instance
 * as many requests as the other, so its line kept growing until 4,100 waited, the 384 MB heap was full and it froze
 * again; with the line full, the next request is turned away at once. The live seat map stays open for as long as the
 * page does, so it never waits here, and neither do the health checks.
 */
@Configuration
public class RequestLimitConfig {

    @Bean
    FilterRegistrationBean<RequestLimitFilter> requestLimitFilter(RequestLimitProperties properties) {
        FilterRegistrationBean<RequestLimitFilter> registration = new FilterRegistrationBean<>(
                new RequestLimitFilter(properties.maxConcurrent(), properties.maxWaiting(), properties.maxWait()));
        // Ahead of security and the observations: a request waiting at the door holds almost nothing
        registration.setOrder(Ordered.HIGHEST_PRECEDENCE);
        return registration;
    }

    /** One permit for each request running; the semaphore is fair, so the waiting go in by order of arrival. */
    static final class RequestLimitFilter extends OncePerRequestFilter {

        private static final String BUSY = """
                {"type":"urn:soldout:problem:busy","title":"Muita gente agora","status":503,\
                "detail":"Muita gente comprando ao mesmo tempo. Tente de novo em instantes."}""";

        private final Semaphore permits;
        private final AtomicInteger waiting = new AtomicInteger();
        private final int maxWaiting;
        private final Duration maxWait;

        RequestLimitFilter(int maxConcurrent, int maxWaiting, Duration maxWait) {
            this.permits = new Semaphore(maxConcurrent, true);
            this.maxWaiting = maxWaiting;
            this.maxWait = maxWait;
        }

        @Override
        protected boolean shouldNotFilter(HttpServletRequest request) {
            String path = request.getRequestURI();
            return path.endsWith("/stream") || path.startsWith("/actuator/");
        }

        @Override
        protected void doFilterInternal(HttpServletRequest request, HttpServletResponse response, FilterChain chain)
                throws ServletException, IOException {
            if (!enter()) {
                response.setStatus(HttpStatus.SERVICE_UNAVAILABLE.value());
                response.setHeader(HttpHeaders.RETRY_AFTER, "1");
                response.setContentType(MediaType.APPLICATION_PROBLEM_JSON_VALUE);
                response.setCharacterEncoding("UTF-8");
                response.getWriter().write(BUSY);
                return;
            }
            try {
                chain.doFilter(request, response);
            } finally {
                permits.release();
            }
        }

        private boolean enter() {
            try {
                // With a timeout, even of zero, the fair semaphore never lets a request pass the ones waiting
                if (permits.tryAcquire(0, TimeUnit.NANOSECONDS)) {
                    return true;
                }
                if (waiting.incrementAndGet() > maxWaiting) {
                    waiting.decrementAndGet();
                    return false;
                }
                try {
                    return permits.tryAcquire(maxWait.toNanos(), TimeUnit.NANOSECONDS);
                } finally {
                    waiting.decrementAndGet();
                }
            } catch (InterruptedException interrupted) {
                Thread.currentThread().interrupt();
                return false;
            }
        }
    }
}
