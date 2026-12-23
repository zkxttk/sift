package cn.sift.controller;

import cn.sift.service.StatsService;
import java.time.Instant;
import java.util.List;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1")
public class StatsController {
  private final StatsService service;

  public StatsController(StatsService service) {
    this.service = service;
  }

  @GetMapping("/stats/{subject}/{id}")
  public Object stats(
      @PathVariable String subject,
      @PathVariable int id,
      @RequestParam(required = false) Instant from,
      @RequestParam(required = false) Instant to,
      @RequestParam(required = false) Integer contestId,
      @RequestParam(required = false) Integer difficulty,
      @RequestParam(required = false) List<Integer> tagIds,
      @RequestParam(defaultValue = "") String keyword) {
    return service.stats(subject, id, from, to, contestId, difficulty, tagIds, keyword);
  }
}
