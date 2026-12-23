package cn.sift.controller;

import cn.sift.dto.ContestRequests.*;
import cn.sift.service.ContestService;
import java.util.Map;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1")
public class ContestController {
  private final ContestService service;

  public ContestController(ContestService service) {
    this.service = service;
  }

  @GetMapping("/contests")
  public Object list(@RequestParam Map<String, String> args) {
    return service.list(args);
  }

  @GetMapping("/contests/{cid}")
  public Object detail(@PathVariable int cid) {
    return service.detail(cid);
  }

  @PostMapping("/contests")
  public Object create(@RequestBody Write w) {
    return service.create(w);
  }

  @PutMapping("/contests/{cid}")
  public Object write(@PathVariable(required = false) Integer cid, @RequestBody Write w) {
    return service.write(cid, w);
  }

  @DeleteMapping("/contests/{cid}")
  public Object delete(@PathVariable int cid) {
    return service.delete(cid);
  }

  @PutMapping("/admin/contests/{cid}/rating")
  public Object rating(@PathVariable int cid, @RequestBody Rating r) {
    return service.rating(cid, r);
  }

  @PostMapping("/contests/{cid}/actions")
  public Object action(@PathVariable int cid, @RequestBody Action action) {
    return service.action(cid, action);
  }

  @PostMapping("/contests/{cid}/registrations")
  public Object register(@PathVariable int cid) {
    return service.register(cid);
  }

  @GetMapping("/contests/{cid}/registrations")
  public Object registrations(@PathVariable int cid) {
    return service.registrations(cid);
  }

  @PostMapping("/contests/{cid}/invitations")
  public Object invite(@PathVariable int cid, @RequestBody Invite i) {
    return service.invite(cid, i);
  }

  @PutMapping("/contests/{cid}/registrations/{uid}")
  public Object decide(@PathVariable int cid, @PathVariable int uid, @RequestBody Decision d) {
    return service.decide(cid, uid, d);
  }

  @GetMapping("/contests/{cid}/problems")
  public Object problems(@PathVariable int cid) {
    return service.problems(cid);
  }

  @GetMapping("/contests/{cid}/problems/{pid}")
  public Object problem(@PathVariable int cid, @PathVariable int pid) {
    return service.problem(cid, pid);
  }

  @GetMapping("/contests/{cid}/board")
  public Object board(@PathVariable int cid) {
    return service.board(cid);
  }

  @GetMapping("/me/ratings")
  public Object ratings() {
    return service.ratings();
  }
}
