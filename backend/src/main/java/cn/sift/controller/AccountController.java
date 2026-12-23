package cn.sift.controller;

import cn.sift.dto.AccountRequests.*;
import cn.sift.service.AccountService;
import org.springframework.security.web.csrf.CsrfToken;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1")
public class AccountController {
  private final AccountService service;

  public AccountController(AccountService service) {
    this.service = service;
  }

  @GetMapping("/auth/csrf")
  public Object csrf(CsrfToken token) {
    return service.csrf(token);
  }

  @PostMapping("/auth/register")
  public Object register(@RequestBody User u) {
    return service.register(u);
  }

  @PostMapping("/users")
  public Object add(@RequestBody User u) {
    return service.add(u);
  }

  @PostMapping("/auth/login")
  public Object login(@RequestBody Login l) {
    return service.login(l);
  }

  @PostMapping("/auth/logout")
  public Object logout() {
    return service.logout();
  }

  @GetMapping("/me")
  public Object me() {
    return service.me();
  }

  @PatchMapping("/me")
  public Object profile(@RequestBody Profile p) {
    return service.profile(p);
  }

  @PutMapping("/me/password")
  public Object password(@RequestBody Password p) {
    return service.password(p);
  }

  @GetMapping("/users")
  public Object users(
      @RequestParam(defaultValue = "") String keyword,
      @RequestParam(required = false) Integer role,
      @RequestParam(required = false) Integer status,
      @RequestParam(defaultValue = "") String school) {
    return service.users(keyword, role, status, school);
  }

  @GetMapping("/users/{uid}")
  public Object user(@PathVariable int uid) {
    return service.user(uid);
  }

  @PutMapping("/users/{uid}/status")
  public Object status(@PathVariable int uid, @RequestBody State st) {
    return service.status(uid, st);
  }

  @DeleteMapping({"/me", "/users/{uid}"})
  public Object remove(@PathVariable(required = false) Integer uid) {
    return service.remove(uid);
  }

  @PatchMapping("/users/{uid}")
  public Object modify(@PathVariable int uid, @RequestBody UserPatch p) {
    return service.modify(uid, p);
  }

  @PutMapping("/users/{uid}/role")
  public Object role(@PathVariable int uid, @RequestBody Role p) {
    return service.role(uid, p);
  }

  @GetMapping("/logs/{type}")
  public Object logs(
      @PathVariable String type,
      @RequestParam(required = false) Integer userId,
      @RequestParam(defaultValue = "") String action) {
    return service.logs(type, userId, action);
  }
}
