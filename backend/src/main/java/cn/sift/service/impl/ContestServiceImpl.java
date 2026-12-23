package cn.sift.service.impl;

import cn.sift.common.Actor;
import cn.sift.common.Core;
import cn.sift.dto.ContestRequests.*;
import cn.sift.mapper.ContestMapper;
import cn.sift.service.ContestService;
import cn.sift.service.ProblemService;
import java.sql.Timestamp;
import java.time.Duration;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class ContestServiceImpl extends Core implements ContestService {
  private final ContestMapper mapper;
  private final ProblemService problems;
  private final ScoringService scores;

  public ContestServiceImpl(ContestMapper mapper, ProblemService problems, ScoringService scores) {
    this.mapper = mapper;
    this.problems = problems;
    this.scores = scores;
  }

  boolean sees(Map<String, Object> c, Actor a) {
    if (a.role() == 2) return true;
    if ("DRAFT".equals(c.get("state")) && n(c, "creatorId") != a.id()) return false;
    return c.get("groupId") == null || member(n(c, "groupId"), a.id());
  }

  @Override
  public Map<String, Object> get(int cid, boolean lock) {
    var a = actor();
    var c = required(mapper.findContest(a.id(), cid, lock));
    exists(sees(c, a));
    return c;
  }

  @Override
  public Object list(Map<String, String> args) {
    var a = actor();
    var data = mapper.listContests(a.id());
    data.removeIf(
        c ->
            !sees(c, a)
                || !c.get("title").toString().contains(args.getOrDefault("keyword", ""))
                || List.of("phase", "groupId", "creatorId", "visibility").stream()
                    .anyMatch(
                        k -> args.containsKey(k) && !args.get(k).equals(String.valueOf(c.get(k)))));
    return page(data);
  }

  @Override
  public Object detail(int cid) {
    var c = get(cid, false);
    c.put("description", read(required(mapper.findDescription(cid)).get("desc_path")));
    c.put("serverTime", clock.instant());
    c.put("languages", mapper.listLanguages(cid));
    c.put("captain", captain(n(c, "groupId"), actor().id()));
    if (n(c, "creatorId") == actor().id() && "DRAFT".equals(c.get("state")))
      c.put("problems", entries(cid));
    return ok(c);
  }

  @Override
  public List<Map<String, Object>> entries(int cid) {
    return mapper.listEntries(cid);
  }

  @Transactional
  @Override
  public Object create(Write w) {
    return write(null, w);
  }

  @Transactional
  @Override
  public Object write(Integer cid, Write w) {
    var a = actor();
    allow(a.role() != 2);
    valid(
        w.visibility() != null
            && Set.of("PUBLIC", "PRIVATE").contains(w.visibility())
            && w.visibility().equals(w.groupId() == null ? "PUBLIC" : "PRIVATE")
            && !w.makeupOpen());
    if (w.groupId() != null) allow(member(w.groupId(), a.id()));
    valid(
        w.languages() != null
            && !w.languages().isEmpty()
            && w.problems() != null
            && !w.problems().isEmpty()
            && w.problems().size() <= 100
            && w.registerBeginTime() != null
            && w.registerEndTime() != null
            && w.contestBeginTime() != null
            && w.contestEndTime() != null
            && w.registerBeginTime().isBefore(w.registerEndTime())
            && !w.registerEndTime().isAfter(w.contestBeginTime())
            && w.contestBeginTime().isBefore(w.contestEndTime())
            && w.frozenTime() >= 0
            && w.frozenTime()
                <= Duration.between(w.contestBeginTime(), w.contestEndTime()).toMinutes());
    if (cid != null) {
      var c = get(cid, true);
      allow(a.id() == n(c, "creatorId"));
      check("DRAFT".equals(c.get("state")));
      mapper.clearEntries(cid);
      mapper.clearLanguages(cid);
    }
    if (cid == null) {
      mapper.insertContest(
          text(w.title(), 20),
          a.id(),
          save(Objects.toString(w.description(), "")),
          w.groupId(),
          w.groupId() == null,
          w.frozenTime(),
          Timestamp.from(w.registerBeginTime()),
          Timestamp.from(w.registerEndTime()),
          Timestamp.from(w.contestBeginTime()),
          Timestamp.from(w.contestEndTime()));
      cid = last();
    } else {

      mapper.updateContest(
          text(w.title(), 20),
          a.id(),
          save(Objects.toString(w.description(), "")),
          w.groupId(),
          w.groupId() == null,
          w.frozenTime(),
          Timestamp.from(w.registerBeginTime()),
          Timestamp.from(w.registerEndTime()),
          Timestamp.from(w.contestBeginTime()),
          Timestamp.from(w.contestEndTime()),
          cid);
    }
    for (int lang : w.languages()) {
      valid(lang >= 0 && lang <= 2);
      mapper.insertLanguage(cid, lang);
    }
    for (var p : w.problems()) {
      var row = required(mapper.findAvailableProblem(p.problemId(), a.id()));
      valid(p.seq() > 0);
      mapper.insertEntry(
          cid,
          p.seq(),
          p.problemId(),
          (String)
              (p.title() == null || p.title().isBlank() ? row.get("title") : text(p.title(), 20)));
    }
    return id(cid);
  }

  @Transactional
  @Override
  public Object delete(int cid) {
    var c = get(cid, true);
    allow(actor().id() == n(c, "creatorId"));
    check("DRAFT".equals(c.get("state")));
    mapper.deleteDraft(cid);
    return id(cid);
  }

  @Transactional
  @Override
  public Object rating(int cid, Rating r) {
    var a = actor();
    a.admin();
    var c = get(cid, true);
    check(Set.of("UPCOMING", "REGISTERING", "WAITING").contains(c.get("phase")));
    valid(r.ratingLimit() == null || r.isRated() && r.ratingLimit() == 1600);
    mapper.updateRating(r.isRated(), r.ratingLimit(), r.isRated() ? a.id() : null, cid);
    audit("RATING", cid, r.toString());
    return id(cid);
  }

  @Transactional
  @Override
  public Object action(int cid, Action action) {
    var a = actor();
    var c = get(cid, true);
    int gid = n(c, "groupId");
    boolean owner = a.id() == n(c, "creatorId");
    String phase = c.get("phase").toString();
    switch (text(action.action(), 20)) {
      case "PUBLISH" -> {
        allow(owner);
        check(phase.equals("DRAFT"));
        if (gid != 0) {
          required(mapper.lockTeam(gid));
          allow(member(gid, a.id()));
        }
        check(mapper.publish(cid, a.id()) == 1);
      }
      case "CANCEL" -> {
        a.admin();
        check(c.get("finalizedAt") == null && "PUBLISHED".equals(c.get("state")));
        mapper.cancel(cid);
        scores.refresh(cid);
      }
      case "END" -> {
        a.admin();
        check(phase.equals("RUNNING"));
        mapper.endEarly(cid);
      }
      case "ARCHIVE" -> {
        allow(owner || a.role() == 2);
        check(c.get("finalizedAt") != null);
        mapper.archive(cid);
      }
      case "OPEN_MAKEUP" -> {
        allow(captain(gid, a.id()));
        check(phase.equals("ENDED"));
        mapper.openMakeup(cid);
      }
      default -> valid(false);
    }
    audit(action.action(), cid, Objects.toString(action.reason(), ""));
    return id(cid);
  }

  @Transactional
  @Override
  public Object register(int cid) {
    var a = actor();
    var c = get(cid, true);
    check("REGISTERING".equals(c.get("phase")));
    int gid = n(c, "groupId");
    String prev = Objects.toString(c.get("myState"), "");
    check(Set.of("", "REJECTED", "INVITED").contains(prev));
    boolean auto = gid == 0 || captain(gid, a.id()) || prev.equals("INVITED");
    Integer mid =
        gid == 0 || captain(gid, a.id())
            ? null
            : n(required(mapper.lockMembership(a.id(), gid)), "id");
    String state = auto ? "APPROVED" : "PENDING";
    mapper.saveRegistration(a.id(), cid, mid, state);
    notifyUser(a.id(), "REGISTRATION", UUID.randomUUID(), "报名状态 " + state, cid);
    return ok(map("id", cid, "state", state));
  }

  @Override
  public Object registrations(int cid) {
    var a = actor();
    var c = get(cid, false);
    allow(a.role() == 2 || captain(n(c, "groupId"), a.id()) || a.id() == n(c, "creatorId"));
    return page(mapper.listRegistrations(cid));
  }

  @Transactional
  @Override
  public Object invite(int cid, Invite i) {
    var c = get(cid, true);
    int gid = n(c, "groupId");
    allow(captain(gid, actor().id()));
    check("REGISTERING".equals(c.get("phase")));
    valid(i.userIds() != null);
    var out = new ArrayList<>();
    for (int uid : i.userIds()) {
      boolean sent = mapper.invite(cid, uid, gid) > 0;
      if (sent) notifyUser(uid, "REGISTRATION", "invite" + cid, "收到比赛邀请", cid);
      out.add(map("userId", uid, "state", sent ? "INVITED" : "SKIPPED"));
    }
    return ok(out);
  }

  @Transactional
  @Override
  public Object decide(int cid, int uid, Decision d) {
    var c = get(cid, true);
    var a = actor();
    var r = required(mapper.lockRegistration(cid, uid));
    if (a.role() == 2) {
      check(Set.of("PUBLISHED", "ARCHIVED").contains(c.get("state")));
      boolean invalid = "INVALID".equals(d.state());
      check(
          invalid && "APPROVED".equals(r.get("state"))
              || "APPROVED".equals(d.state()) && "INVALID".equals(r.get("state")));
      scores.freeze(cid);
      text(d.reason(), 200);
    } else {
      allow(captain(n(c, "groupId"), a.id()));
      check(
          Set.of("REGISTERING", "WAITING").contains(c.get("phase"))
              && "PENDING".equals(r.get("state")));
      valid(Set.of("APPROVED", "REJECTED").contains(d.state()));
    }
    check(mapper.reviewRegistration(d.state(), d.reason(), cid, uid, a.role() == 2) == 1);
    int key = audit("REGISTRATION", cid + "/" + uid, d.toString());
    notifyUser(uid, "REGISTRATION", key, "报名状态 " + d.state(), cid);
    scores.refresh(cid);
    return id(cid);
  }

  @Override
  public Object problems(int cid) {
    problems.contestAccess(cid);
    return page(entries(cid));
  }

  @Override
  public Object problem(int cid, int pid) {
    problems.contestAccess(cid);
    var p = problems.detailOf(pid, cid);
    p.put("title", required(mapper.problemTitle(cid, pid)).get("title"));
    return ok(p);
  }

  @Transactional
  @Override
  public Object board(int cid) {
    var c = get(cid, true);
    check(!Set.of("DRAFT", "CANCELLED").contains(c.get("state")));
    return ok(scores.board(cid, actor().role() == 2));
  }

  @Override
  public Object ratings() {
    return page(mapper.ratingHistory(actor().id()));
  }
}
