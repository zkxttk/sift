package cn.sift;

import cn.sift.service.AccountService;
import java.io.IOException;
import java.time.Clock;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.TimeZone;
import org.springframework.boot.*;
import org.springframework.boot.autoconfigure.*;
import org.springframework.context.annotation.Bean;
import org.springframework.scheduling.annotation.EnableScheduling;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.web.bind.annotation.*;

@SpringBootApplication(
    exclude =
        org.springframework.boot.autoconfigure.security.servlet.UserDetailsServiceAutoConfiguration
            .class)
@EnableScheduling
public class Sift {
  public static void main(String[] args) {
    TimeZone.setDefault(TimeZone.getTimeZone("UTC"));
    SpringApplication.run(Sift.class, args);
  }

  @Bean
  SecurityFilterChain chain(HttpSecurity http) throws Exception {
    return http.authorizeHttpRequests(
            a ->
                a.requestMatchers("/api/v1/auth/**")
                    .permitAll()
                    .requestMatchers(
                        org.springframework.http.HttpMethod.GET,
                        "/api/v1/problems",
                        "/api/v1/problems/*",
                        "/api/v1/problems/*/tutorials",
                        "/api/v1/tags")
                    .permitAll()
                    .requestMatchers("/api/**")
                    .access(
                        (authentication, context) -> {
                          var session = context.getRequest().getSession(false);
                          return new org.springframework.security.authorization
                              .AuthorizationDecision(
                              session != null && session.getAttribute("uid") instanceof Integer);
                        })
                    .anyRequest()
                    .permitAll())
        .exceptionHandling(
            e ->
                e.authenticationEntryPoint(
                        (req, res, ex) -> {
                          res.setStatus(401);
                          res.setContentType("application/json");
                          res.getWriter()
                              .write(
                                  "{\"code\":\"LOGIN_REQUIRED\",\"message\":\"Login required\"}");
                        })
                    .accessDeniedHandler(
                        (req, res, ex) -> {
                          res.setStatus(403);
                          res.setContentType("application/json");
                          res.getWriter()
                              .write("{\"code\":\"FORBIDDEN\",\"message\":\"Refresh CSRF token\"}");
                        }))
        .build();
  }

  @Bean
  org.springframework.boot.autoconfigure.jackson.Jackson2ObjectMapperBuilderCustomizer utc() {
    return b ->
        b.serializerByType(
            LocalDateTime.class,
            new com.fasterxml.jackson.databind.JsonSerializer<LocalDateTime>() {
              public void serialize(
                  LocalDateTime v,
                  com.fasterxml.jackson.core.JsonGenerator gen,
                  com.fasterxml.jackson.databind.SerializerProvider provider)
                  throws IOException {
                gen.writeString(v.toInstant(ZoneOffset.UTC).toString());
              }
            });
  }

  @Bean
  Clock clock() {
    return Clock.systemUTC();
  }

  @Bean
  ApplicationRunner seed(AccountService accounts) {
    return a -> {
      String p = System.getenv("SIFT_ADMIN_PASSWORD");
      if (p != null) accounts.bootstrap(p);
    };
  }
}
