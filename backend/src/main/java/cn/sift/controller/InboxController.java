package cn.sift.controller;

import cn.sift.dto.InboxRequests.*;
import cn.sift.service.InboxService;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.servlet.mvc.method.annotation.SseEmitter;

@RestController
@RequestMapping("/api/v1")
public class InboxController {
  private final InboxService service;

  public InboxController(InboxService service) {
    this.service = service;
  }

  @GetMapping("/messages")
  public Object messages(
      @RequestParam(required = false) String kind,
      @RequestParam(defaultValue = "false") boolean unread) {
    return service.messages(kind, unread);
  }

  @GetMapping("/messages/{mid}")
  public Object message(@PathVariable int mid) {
    return service.message(mid);
  }

  @GetMapping("/messages/unread-count")
  public Object unread() {
    return service.unread();
  }

  @PutMapping("/messages/read-all")
  public Object all() {
    return service.all();
  }

  @PutMapping("/messages/{mid}/read")
  public Object readOne(@PathVariable int mid) {
    return service.readOne(mid);
  }

  @DeleteMapping("/messages/{mid}")
  public Object drop(@PathVariable int mid) {
    return service.drop(mid);
  }

  @PostMapping("/announcements")
  public Object send(@RequestBody Announcement a) {
    return service.send(a);
  }

  @GetMapping("/messages/stream")
  public SseEmitter stream() {
    return service.stream();
  }

  @GetMapping("/monitor/summary")
  public Object summary() {
    return service.summary();
  }

  @GetMapping("/monitor/errors")
  public Object errors() {
    return service.errors();
  }

  @PutMapping("/monitor/queue")
  public Object pause(@RequestBody Pause p) {
    return service.pause(p);
  }
}
