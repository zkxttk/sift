package cn.sift.service.impl;

import cn.sift.common.Core;
import cn.sift.dto.InboxRequests.*;
import cn.sift.mapper.InboxMapper;
import cn.sift.service.InboxService;
import com.zaxxer.hikari.HikariDataSource;
import jakarta.servlet.http.HttpSession;
import java.util.Map;
import java.util.Objects;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.servlet.mvc.method.annotation.SseEmitter;

@Service
public class InboxServiceImpl extends Core implements InboxService {
  private final InboxMapper mapper;
  private final HikariDataSource pool;
  private final JudgeWorker worker;

  public InboxServiceImpl(InboxMapper mapper, HikariDataSource pool, JudgeWorker worker) {
    this.mapper = mapper;
    this.pool = pool;
    this.worker = worker;
  }

  @Override
  public Object messages(String kind, boolean unread) {
    return page(mapper.listMessages(actor().id(), kind, unread));
  }

  @Override
  public Object message(int mid) {
    return ok(required(mapper.findMessage(actor().id(), mid)));
  }

  @Override
  public Object unread() {
    return ok(map("count", mapper.countUnread(actor().id())));
  }

  @Override
  public Object all() {
    mapper.markAllRead(actor().id());
    return ok(null);
  }

  @Override
  public Object readOne(int mid) {
    mapper.markRead(actor().id(), mid);
    return id(mid);
  }

  @Override
  public Object drop(int mid) {
    mapper.deleteMessage(actor().id(), mid);
    return id(mid);
  }

  @Override
  @Transactional
  public Object send(Announcement a) {
    actor().admin();
    valid(a.requestId() != null);
    int count =
        mapper.sendAnnouncement(actor().id(), text(a.content(), 200), a.requestId().toString());
    return ok(map("count", count));
  }

  @Scheduled(fixedDelay = 30000)
  void remind() {
    mapper.insertReminders();
  }

  record Listener(int uid, HttpSession session, SseEmitter emitter) {}

  final Map<Listener, Integer> streams = new java.util.concurrent.ConcurrentHashMap<>();

  @Override
  public SseEmitter stream() {
    int uid = actor().id();
    var emitter = new SseEmitter(180000L);
    var l = new Listener(uid, req.getSession(), emitter);
    streams.put(l, 0);
    emitter.onCompletion(() -> streams.remove(l));
    emitter.onTimeout(emitter::complete);
    return emitter;
  }

  @Scheduled(fixedDelay = 3000)
  void events() {
    streams.forEach(
        (l, last) -> {
          try {
            if (!Objects.equals(l.session.getAttribute("uid"), l.uid))
              throw new IllegalStateException();
            int mid = mapper.latestMessageId(l.uid);
            if (mid > last) {
              l.emitter.send(mid);
              streams.replace(l, mid);
            }
          } catch (Exception e) {
            streams.remove(l);
            l.emitter.complete();
          }
        });
  }

  @Override
  public Object summary() {
    actor().admin();
    var m = required(mapper.queueSummary());
    m.put("recent", mapper.countRecentSubmissions());
    m.put("online", worker.online);
    m.put("nodes", mapper.listNodes());
    m.put("paused", mapper.queuePaused() > 0);
    var p = pool.getHikariPoolMXBean();
    m.put(
        "connections",
        map(
            "active",
            p.getActiveConnections(),
            "idle",
            p.getIdleConnections(),
            "waiting",
            p.getThreadsAwaitingConnection()));
    return ok(m);
  }

  @Override
  public Object errors() {
    actor().admin();
    return page(mapper.recentFailures());
  }

  @Transactional
  @Override
  public Object pause(Pause p) {
    actor().admin();
    mapper.updateQueue(p.paused());
    audit(p.paused() ? "PAUSE" : "RESUME", 1, text(p.reason(), 200));
    return summary();
  }
}
