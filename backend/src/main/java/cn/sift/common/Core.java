package cn.sift.common;

import cn.sift.mapper.CommonMapper;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import jakarta.servlet.http.HttpServletRequest;
import java.io.IOException;
import java.io.UncheckedIOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.time.Clock;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Optional;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import org.springframework.transaction.support.TransactionTemplate;

public abstract class Core {
  @Autowired protected CommonMapper commonMapper;
  @Autowired protected HttpServletRequest req;
  @Autowired protected ObjectMapper json;
  @Autowired protected Clock clock;
  @Autowired protected TransactionTemplate tx;

  @Value("${SIFT_STORAGE:${user.home}/.sift/storage}")
  protected String storage;

  protected static final BCryptPasswordEncoder encoder = new BCryptPasswordEncoder();

  public static Map<String, Object> map(Object... pairs) {
    var m = new LinkedHashMap<String, Object>();
    for (int i = 0; i < pairs.length; i += 2) m.put((String) pairs[i], pairs[i + 1]);
    return m;
  }

  protected static Object ok(Object d) {
    return map("code", "OK", "data", d, "traceId", UUID.randomUUID().toString());
  }

  protected static Object id(int i) {
    return ok(map("id", i));
  }

  protected static void valid(boolean b) {
    if (!b) throw new Fail(400, "INVALID_FIELD", "请检查必填项、格式和范围");
  }

  protected static void allow(boolean b) {
    if (!b) throw new Fail(403, "FORBIDDEN", "无操作权限");
  }

  protected static void check(boolean b) {
    if (!b) throw new Fail(409, "STATE_CONFLICT", "当前状态不允许该操作");
  }

  protected static void exists(boolean b) {
    if (!b) throw new Fail(404, "NOT_FOUND", "资源不存在");
  }

  protected static int num(Object n) {
    return n == null ? 0 : Integer.parseInt(n.toString());
  }

  protected static int n(Map<String, ?> m, String k) {
    return num(m.get(k));
  }

  protected static boolean yes(Object o) {
    return Boolean.TRUE.equals(o) || "1".equals(String.valueOf(o));
  }

  protected static String text(String s, int max) {
    valid(s != null && !s.isBlank() && s.length() <= max);
    return s;
  }

  protected int last() {
    return commonMapper.lastInsertId();
  }

  protected static Integer nullableInt(Object value) {
    return value == null ? null : ((Number) value).intValue();
  }

  protected static Map<String, Object> required(Map<String, Object> row) {
    exists(row != null);
    return row;
  }

  protected Object page(List<?> items) {
    return page(items, map());
  }

  protected Object page(List<?> items, Map<String, Object> extra) {
    int p = num(Optional.ofNullable(req.getParameter("page")).orElse("1")),
        s = num(Optional.ofNullable(req.getParameter("size")).orElse("20"));
    valid(p > 0 && p <= 10000000 && s > 0 && s <= 100);
    int i = Math.min(items.size(), (p - 1) * s);
    extra.putAll(
        map(
            "items",
            items.subList(i, Math.min(items.size(), i + s)),
            "total",
            items.size(),
            "page",
            p,
            "size",
            s));
    return ok(extra);
  }

  protected Actor actor() {
    var a = guest();
    if (a.id() == 0) throw new Fail(401, "LOGIN_REQUIRED", "请先登录");
    return a;
  }

  protected Actor guest() {
    var session = req.getSession(false);
    if (session != null && session.getAttribute("uid") instanceof Integer uid) {
      var l = commonMapper.findSessionUser(uid);
      if (!l.isEmpty()) {
        var u = l.getFirst();
        if (Objects.equals(session.getAttribute("stamp"), stamp(u)))
          return new Actor(uid, n(u, "role"), n(u, "status"));
      }
      session.invalidate();
    }
    return new Actor(0, -1, 0);
  }

  protected static String stamp(Map<String, Object> u) {
    return u.get("pwd") + ":" + u.get("role");
  }

  protected int audit(String action, Object target, String detail) {
    commonMapper.insertAudit(actor().id(), action, String.valueOf(target), detail);
    return last();
  }

  protected void notifyUser(int uid, String kind, Object key, String content, int target) {
    commonMapper.insertMessage(uid, kind, key.toString(), content, target);
  }

  protected String encode(Object o) {
    try {
      return json.writeValueAsString(o);
    } catch (Exception e) {
      throw new IllegalStateException(e);
    }
  }

  protected JsonNode decode(String s) {
    try {
      return json.readTree(s);
    } catch (Exception e) {
      throw new IllegalStateException(e);
    }
  }

  protected String save(String body) {
    try {
      Path root = Files.createDirectories(Path.of(storage));
      String key = UUID.randomUUID().toString();
      Path dest = root.resolve(key), tmp = Files.createTempFile(root, "obj", ".tmp");
      TransactionSynchronizationManager.registerSynchronization(
          new TransactionSynchronization() {
            public void afterCompletion(int state) {
              if (state == STATUS_ROLLED_BACK)
                try {
                  Files.deleteIfExists(dest);
                } catch (IOException ignored) {
                }
            }
          });
      try {
        Files.writeString(tmp, body);
        Files.move(tmp, dest, StandardCopyOption.ATOMIC_MOVE);
      } finally {
        Files.deleteIfExists(tmp);
      }
      return key;
    } catch (IOException e) {
      throw new UncheckedIOException(e);
    }
  }

  protected String read(Object key) {
    String s = key.toString();
    valid(UUID.fromString(s).toString().equals(s));
    Path p = Path.of(storage, s);
    allow(!Files.isSymbolicLink(p));
    try {
      return Files.readString(p);
    } catch (IOException e) {
      throw new UncheckedIOException(e);
    }
  }

  protected boolean member(int gid, int uid) {
    return commonMapper.countMembership(uid, gid) > 0;
  }

  protected boolean captain(int gid, int uid) {
    return commonMapper.countCaptain(gid, uid) > 0;
  }

  protected void publicStats() {
    if (actor().role() != 2 && commonMapper.countFrozenContests() > 0)
      throw new Fail(409, "FROZEN", "封榜期间统计暂缓更新");
  }
}
