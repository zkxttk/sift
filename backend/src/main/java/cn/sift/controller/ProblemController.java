package cn.sift.controller;

import cn.sift.dto.ProblemRequests.*;
import cn.sift.service.ProblemService;
import java.util.List;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1")
public class ProblemController {
  private final ProblemService service;

  public ProblemController(ProblemService service) {
    this.service = service;
  }

  @GetMapping("/problems")
  public Object list(
      @RequestParam(required = false) String keyword,
      @RequestParam(required = false) Integer difficulty,
      @RequestParam(required = false) Integer creatorId,
      @RequestParam(required = false) Boolean passed,
      @RequestParam(required = false) List<Integer> tagIds,
      @RequestParam(required = false) String sort,
      @RequestParam(required = false) String order,
      @RequestParam(required = false) Integer contestId) {
    return service.list(keyword, difficulty, creatorId, passed, tagIds, sort, order, contestId);
  }

  @GetMapping("/problems/{pid}")
  public Object detail(@PathVariable int pid) {
    return service.detail(pid);
  }

  @PostMapping("/problems")
  public Object create(@RequestBody Write w) {
    return service.create(w);
  }

  @PutMapping("/problems/{pid}")
  public Object write(@PathVariable(required = false) Integer pid, @RequestBody Write w) {
    return service.write(pid, w);
  }

  @DeleteMapping("/problems/{pid}")
  public Object delete(@PathVariable int pid) {
    return service.delete(pid);
  }

  @GetMapping("/problems/{pid}/cases")
  public Object cases(@PathVariable int pid) {
    return service.cases(pid);
  }

  @PutMapping("/problems/{pid}/cases")
  public Object replace(@PathVariable int pid, @RequestBody Cases c) {
    return service.replace(pid, c);
  }

  @GetMapping("/tags")
  public Object tags() {
    return service.tags();
  }

  @PostMapping("/tags")
  public Object add(@RequestBody Tag t) {
    return service.add(t);
  }

  @PutMapping("/tags/{tag}")
  public Object rename(@PathVariable int tag, @RequestBody Tag t) {
    return service.rename(tag, t);
  }

  @DeleteMapping("/tags/{tag}")
  public Object drop(@PathVariable int tag) {
    return service.drop(tag);
  }

  @GetMapping("/problems/{pid}/tutorials")
  public Object tutorials(@PathVariable int pid) {
    return service.tutorials(pid);
  }

  @PostMapping("/problems/{pid}/tutorials")
  public Object post(@PathVariable int pid, @RequestBody Body b) {
    return service.post(pid, b);
  }

  @PutMapping("/tutorials/{tid}")
  public Object edit(@PathVariable int tid, @RequestBody Body b) {
    return service.edit(tid, b);
  }

  @DeleteMapping("/tutorials/{tid}")
  public Object hide(@PathVariable int tid) {
    return service.hide(tid);
  }

  @GetMapping("/me/makeups")
  public Object makeups(
      @RequestParam(required = false) Integer contestId,
      @RequestParam(required = false) Boolean done,
      @RequestParam(required = false) Integer difficulty,
      @RequestParam(required = false) List<Integer> tagIds) {
    return service.makeups(contestId, done, difficulty, tagIds);
  }
}
