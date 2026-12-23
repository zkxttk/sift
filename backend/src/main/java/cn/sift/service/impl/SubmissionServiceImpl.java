package cn.sift.service.impl;

import cn.sift.common.Core;
import cn.sift.common.Fail;
import cn.sift.dto.SubmissionRequests.*;
import cn.sift.mapper.SubmissionMapper;
import cn.sift.service.ContestService;
import cn.sift.service.ProblemService;
import cn.sift.service.SubmissionService;
import java.util.List;
import java.util.Objects;
import java.util.Set;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class SubmissionServiceImpl extends Core implements SubmissionService {
  private final SubmissionMapper mapper;
  private final ProblemService problems;
  private final ScoringService scoring;
  private final ContestService contests;

  public SubmissionServiceImpl(
      SubmissionMapper mapper,
      ProblemService problems,
      ScoringService scoring,
      ContestService contests) {
    this.mapper = mapper;
    this.problems = problems;
    this.scoring = scoring;
    this.contests = contests;
  }

  @Transactional
  @Override
  public Object submit(Submit b) {
    int uid = actor().id();
    valid(
        b.requestId() != null
            && b.source() != null
            && !b.source().isBlank()
            && b.lang() != null
            && b.lang() >= 0
            && b.lang() <= 2
            && b.kind() != null
            && Set.of("PRACTICE", "CONTEST", "MAKEUP").contains(b.kind())
            && (b.contestId() == null) == b.kind().equals("PRACTICE"));
    if (b.source().getBytes(java.nio.charset.StandardCharsets.UTF_8).length > 65536)
      throw new Fail(413, "TOO_LARGE", "源码不能超过 64 KiB");
    var u = required(mapper.lockUser(uid));
    var dup = mapper.findDuplicate(uid, b.requestId().toString());
    if (!dup.isEmpty()) {
      var d = dup.getFirst();
      check(
          n(d, "problem_id") == b.problemId()
              && Objects.equals(d.get("contest_id"), b.contestId())
              && d.get("kind").equals(b.kind())
              && n(d, "lang") == b.lang()
              && read(d.get("submit_code_path")).equals(b.source()));
      return detail(n(d, "id"));
    }
    var mids = mapper.lockMembership(uid);
    Integer mid = mids.isEmpty() ? null : n(mids.getFirst(), "id");
    if (b.contestId() != null) {
      var c = contests.get(b.contestId(), true);
      allow("APPROVED".equals(c.get("myState")));
      if (b.kind().equals("CONTEST")) {
        check("RUNNING".equals(c.get("phase")));
        scoring.started();
        scoring.freeze(b.contestId());
      } else check(Set.of("ENDED", "ARCHIVED").contains(c.get("phase")));
    }
    required(mapper.lockProblem(b.problemId()));
    problems.visible(b.problemId(), b.contestId());
    check(problems.ready(b.problemId()));
    String key = save(b.source());
    int sid =
        mapper.submitCode(
            uid,
            b.problemId(),
            b.contestId(),
            key,
            b.lang(),
            b.kind(),
            mid,
            b.requestId().toString(),
            n(u, "status") == 0);
    if (sid == -1) throw new Fail(429, "TOO_FREQUENT", "提交间隔至少 5 秒");
    check(sid > 0);
    return detail(sid);
  }

  @Override
  public Object list(
      Integer userId,
      Integer problemId,
      Integer contestId,
      String kind,
      Integer status,
      Integer lang) {
    var a = actor();
    if (userId == null) userId = a.id();
    allow(a.id() == userId || a.role() == 2);
    return page(mapper.listSubmissions(userId, problemId, contestId, kind, status, lang));
  }

  @Override
  public Object detail(int sid) {
    var a = actor();
    var s = required(mapper.findSubmission(sid));
    allow(n(s, "userId") == a.id() || a.role() == 2);
    if (n(s, "userId") != a.id()) s.remove("diagnostic");
    return ok(s);
  }

  @Override
  public Object source(int sid) {
    var a = actor();
    var s = required(mapper.sourceKey(sid));
    allow(a.id() == n(s, "user_id"));
    return ok(map("source", read(s.get("submit_code_path"))));
  }

  @Transactional
  @Override
  public Object rejudge(int sid, Reason reason) {
    actor().admin();
    var s = required(mapper.findContest(sid));
    int cid = "CONTEST".equals(s.get("kind")) ? n(s, "contest_id") : 0;
    return enqueue(cid, List.of(sid), reason);
  }

  @Transactional
  @Override
  public Object again(int cid, Reason reason) {
    actor().admin();
    scoring.freeze(cid);
    return enqueue(cid, mapper.contestSubmissions(cid), reason);
  }

  Object enqueue(int cid, List<Integer> ids, Reason reason) {
    if (cid > 0) {
      scoring.freeze(cid);
      mapper.invalidateSettlement(cid);
    }
    for (int sid : ids) check(mapper.rejudge(sid, cid) == 1);
    audit("REJUDGE", cid > 0 ? cid : ids.getFirst(), text(reason.reason(), 200));
    return ok(map("count", ids.size()));
  }
}
