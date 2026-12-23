package cn.sift.service.impl;

import cn.sift.common.Core;
import cn.sift.common.Fail;
import cn.sift.dto.AccountRequests.*;
import cn.sift.dto.ProblemRequests;
import cn.sift.mapper.AccountMapper;
import cn.sift.service.AccountService;
import cn.sift.service.ProblemService;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.List;
import java.util.Locale;
import java.util.Set;
import org.springframework.security.web.csrf.CsrfToken;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class AccountServiceImpl extends Core implements AccountService {
  private final AccountMapper mapper;
  private final ProblemService problems;

  public AccountServiceImpl(AccountMapper mapper, ProblemService problems) {
    this.mapper = mapper;
    this.problems = problems;
  }

  static String hash(String pw) {
    valid(
        pw != null
            && pw.matches("(?=.*[A-Za-z])(?=.*[0-9]).{8,20}")
            && pw.getBytes(java.nio.charset.StandardCharsets.UTF_8).length <= 72);
    return encoder.encode(pw);
  }

  @Transactional
  @Override
  public void bootstrap(String pw) {
    if (mapper.countAdmins() == 0) {
      int uid = create(new User("admin", pw, "管理员", "管理员", null, null, null, 2), 2);
      if (Boolean.parseBoolean(System.getenv("SIFT_SEED_SAMPLE")) && mapper.countProblems() == 0) {
        var sample = List.of(new ProblemRequests.Point(1, "1 2\n", "3\n"));
        var w =
            new ProblemRequests.Write(
                "A+B",
                "给定两个整数 a 和 b，计算它们的和。",
                "一行，包含两个以空格分隔的整数 a 和 b。",
                "输出一个整数，表示 a + b。",
                "−10⁹ ≤ a, b ≤ 10⁹",
                sample,
                1,
                2000,
                512,
                List.of(),
                true);
        mapper.insertSample(uid, w.title(), save(encode(w)));
        int pid = last();
        problems.points(pid, sample, true);
        problems.points(
            pid,
            List.of(
                new ProblemRequests.Point(1, "-12 7\n", "-5\n"),
                new ProblemRequests.Point(2, "1000000000 1000000000\n", "2000000000\n"),
                new ProblemRequests.Point(3, "0 0\n", "0\n")),
            false);
      }
    }
  }

  @Override
  public int create(User u, int role) {
    String username = text(u.username(), 32).toLowerCase(Locale.ROOT);
    valid(username.matches("[a-z][a-z0-9_]{2,31}") && role >= 0 && role <= 2);
    String sid = role == 0 ? text(u.stuId(), 10).toLowerCase(Locale.ROOT) : null;
    String pwd = hash(u.password());
    int uid =
        mapper.createUser(
            username,
            text(u.name(), 10),
            text(u.nickname(), 10),
            pwd,
            role,
            role == 1 ? text(u.teacherId(), 20) : sid,
            role == 2 ? null : text(u.school(), 20));
    if (uid == 0) throw new Fail(409, "DUPLICATE", "用户名或学号已被使用");
    return uid;
  }

  @Override
  public Object csrf(CsrfToken token) {
    return ok(map("headerName", token.getHeaderName(), "token", token.getToken()));
  }

  @Transactional
  @Override
  public Object register(User u) {
    allow(u.role() == null && u.teacherId() == null);
    return id(create(u, 0));
  }

  @Transactional
  @Override
  public Object add(User u) {
    actor().admin();
    valid(u.role() != null);
    int i = create(u, u.role());
    audit("CREATE", i, "新增账号");
    return id(i);
  }

  @Transactional(noRollbackFor = Fail.class)
  @Override
  public Object login(Login l) {
    String key = text(l.identifier(), 32), ip = req.getRemoteAddr();
    text(l.password(), 100);
    var found = mapper.lockLogin(key);
    var u = found.isEmpty() ? map() : found.getFirst();
    int uid = n(u, "id");
    Fail fail = new Fail(401, "BAD_CREDENTIALS", "账号或密码有误");
    if (uid != 0) {
      var until = (LocalDateTime) u.get("locked_until");
      var now = (LocalDateTime) u.get("dbNow");
      if (n(u, "status") == 2) fail = new Fail(403, "DISABLED", "账号已禁用");
      else if (until != null && until.isAfter(now)) fail = locked(until);
      else if (encoder.matches(l.password(), (String) u.get("pwd"))) fail = null;
    }
    var login =
        mapper.recordLogin(uid == 0 ? null : uid, key, ip, fail == null ? "SUCCESS" : fail.code);
    if (login.get("retryAt") != null) throw locked((LocalDateTime) login.get("retryAt"));
    if (fail != null) throw fail;
    req.getSession().invalidate();
    var s = req.getSession(true);
    s.setAttribute("uid", uid);
    s.setAttribute("stamp", stamp(u));
    return me();
  }

  Fail locked(LocalDateTime t) {
    var f = new Fail(423, "LOCKED", "错误次数过多，账号已锁定");
    f.withData(map("retryAt", t.toInstant(ZoneOffset.UTC)));
    return f;
  }

  @Override
  public Object logout() {
    req.getSession().invalidate();
    return ok(null);
  }

  @Override
  public Object me() {
    return ok(required(mapper.findUser(actor().id())));
  }

  @Override
  public Object profile(Profile p) {
    valid(p.profile() == null || p.profile().length() <= 100);
    mapper.updateProfile(
        p.nickname() == null ? null : text(p.nickname(), 10), p.profile(), actor().id());
    return me();
  }

  @Transactional
  @Override
  public Object password(Password p) {
    int uid = actor().id();
    allow(encoder.matches(text(p.oldPassword(), 20), mapper.lockPassword(uid)));
    mapper.updatePassword(hash(p.newPassword()), uid);
    return logout();
  }

  @Override
  public Object users(String keyword, Integer role, Integer status, String school) {
    actor().admin();
    return page(mapper.listUsers(role, status, keyword, school));
  }

  @Override
  public Object user(int uid) {
    actor().admin();
    return ok(required(mapper.findUser(uid)));
  }

  @Transactional
  @Override
  public Object status(int uid, State st) {
    var a = actor();
    a.admin();
    allow(uid != a.id());
    valid(st.status() >= 0 && st.status() <= 2);
    int log = audit("STATUS", uid, text(st.reason(), 200));
    exists(mapper.updateStatus(st.status(), uid) > 0);
    notifyUser(uid, "ACCOUNT", log, "账号状态已变更为 " + st.status(), uid);
    if (st.status() == 2) Sessions.expire(uid);
    return id(uid);
  }

  @Transactional
  @Override
  public Object remove(Integer uid) {
    var a = actor();
    if (uid == null) uid = a.id();
    else a.admin();
    free(uid);
    audit("DELETE", uid, "注销账号");
    mapper.deleteUser(uid);
    Sessions.expire(uid);
    return ok(null);
  }

  void free(int uid) {
    required(mapper.lockRegistration());
    var u = required(mapper.lockRole(uid));
    if (n(u, "role") == 2) check(mapper.countOtherAdmins(uid) > 0);
    check(
        mapper.countMemberships(uid) + mapper.countOwnedTeams(uid) + mapper.countOpenContests(uid)
            == 0);
  }

  @Transactional
  @Override
  public Object modify(int uid, UserPatch p) {
    actor().admin();
    var u = required(mapper.lockRole(uid));
    mapper.updateDetails(
        p.name() == null ? null : text(p.name(), 10),
        p.nickname() == null ? null : text(p.nickname(), 10),
        p.profile(),
        uid);
    if (p.school() != null) {
      valid(n(u, "role") != 2);
      mapper.updateSchool(text(p.school(), 20), uid, n(u, "role") == 0);
    }
    audit("EDIT_USER", uid, "修改资料");
    return user(uid);
  }

  @Transactional
  @Override
  public Object role(int uid, Role p) {
    actor().admin();
    free(uid);
    valid(p.role() != null && p.role() >= 0 && p.role() <= 2);
    check(mapper.countApplications(uid) == 0);
    switch (p.role()) {
      case 0 -> {
        String stu = text(p.stuId(), 10).toLowerCase(Locale.ROOT);
        check(mapper.countUsername(stu) == 0);
        if (mapper.countStudent(uid) == 0) mapper.insertStudent(uid, stu, text(p.school(), 20));
        else mapper.updateStudent(stu, text(p.school(), 20), uid);
      }
      case 1 -> {
        if (mapper.countTeacher(uid) == 0)
          mapper.insertTeacher(uid, text(p.teacherId(), 20), text(p.school(), 20));
        else mapper.updateTeacher(text(p.teacherId(), 20), text(p.school(), 20), uid);
      }
      case 2 -> mapper.ensureAdmin(uid);
    }
    int event = audit("ROLE", uid, text(p.reason(), 200));
    mapper.updateRole(p.role(), uid);
    notifyUser(uid, "ACCOUNT", event, "角色已变更，请重新登录", uid);
    Sessions.expire(uid);
    return id(uid);
  }

  @Override
  public Object logs(String type, Integer userId, String action) {
    actor().admin();
    valid(Set.of("audit", "login").contains(type));
    return page(
        type.equals("audit") ? mapper.listAuditLogs(userId, action) : mapper.listLoginLogs(userId));
  }
}
