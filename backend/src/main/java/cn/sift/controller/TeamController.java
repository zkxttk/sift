package cn.sift.controller;

import cn.sift.dto.TeamRequests.*;
import cn.sift.service.TeamService;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1")
public class TeamController {
  private final TeamService service;

  public TeamController(TeamService service) {
    this.service = service;
  }

  @GetMapping("/teams")
  public Object list(@RequestParam(defaultValue = "") String keyword) {
    return service.list(keyword);
  }

  @GetMapping("/teams/{gid}")
  public Object team(@PathVariable int gid) {
    return service.team(gid);
  }

  @GetMapping("/students/search")
  public Object students(
      @RequestParam(defaultValue = "") String keyword,
      @RequestParam(defaultValue = "true") boolean unassigned) {
    return service.students(keyword, unassigned);
  }

  @GetMapping("/teachers")
  public Object teachers(@RequestParam(defaultValue = "") String keyword) {
    return service.teachers(keyword);
  }

  @PostMapping("/teams")
  public Object create(@RequestBody Team t) {
    return service.create(t);
  }

  @PatchMapping("/teams/{gid}")
  public Object rename(@PathVariable int gid, @RequestBody Team t) {
    return service.rename(gid, t);
  }

  @PostMapping("/teams/{gid}/members")
  public Object add(@PathVariable int gid, @RequestBody Team t) {
    return service.add(gid, t);
  }

  @GetMapping("/teams/{gid}/members")
  public Object members(@PathVariable int gid) {
    return service.members(gid);
  }

  @PostMapping("/teams/{gid}/applications")
  public Object apply(@PathVariable int gid) {
    return service.apply(gid);
  }

  @GetMapping("/teams/{gid}/applications")
  public Object applications(@PathVariable int gid) {
    return service.applications(gid);
  }

  @PutMapping("/teams/{gid}/applications/{aid}")
  public Object decide(@PathVariable int gid, @PathVariable int aid, @RequestBody Review r) {
    return service.decide(gid, aid, r);
  }

  @PutMapping("/teams/{gid}/captain")
  public Object transfer(@PathVariable int gid, @RequestBody Transfer t) {
    return service.transfer(gid, t);
  }

  @DeleteMapping("/teams/{gid}/members/{uid}")
  public Object leave(@PathVariable int gid, @PathVariable int uid) {
    return service.leave(gid, uid);
  }

  @DeleteMapping("/teams/{gid}")
  public Object dissolve(@PathVariable int gid) {
    return service.dissolve(gid);
  }
}
