package cn.sift.controller;

import cn.sift.dto.SubmissionRequests.*;
import cn.sift.service.SubmissionService;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1")
public class SubmissionController {
  private final SubmissionService service;

  public SubmissionController(SubmissionService service) {
    this.service = service;
  }

  @PostMapping("/submissions")
  @ResponseStatus(org.springframework.http.HttpStatus.ACCEPTED)
  public Object submit(@RequestBody Submit b) {
    return service.submit(b);
  }

  @GetMapping("/submissions")
  public Object list(
      @RequestParam(required = false) Integer userId,
      @RequestParam(required = false) Integer problemId,
      @RequestParam(required = false) Integer contestId,
      @RequestParam(required = false) String kind,
      @RequestParam(required = false) Integer status,
      @RequestParam(required = false) Integer lang) {
    return service.list(userId, problemId, contestId, kind, status, lang);
  }

  @GetMapping("/submissions/{sid}")
  public Object detail(@PathVariable int sid) {
    return service.detail(sid);
  }

  @GetMapping("/submissions/{sid}/source")
  public Object source(@PathVariable int sid) {
    return service.source(sid);
  }

  @PostMapping("/submissions/{sid}/rejudge")
  public Object rejudge(@PathVariable int sid, @RequestBody Reason reason) {
    return service.rejudge(sid, reason);
  }

  @PostMapping("/contests/{cid}/rejudge")
  public Object again(@PathVariable int cid, @RequestBody Reason reason) {
    return service.again(cid, reason);
  }
}
