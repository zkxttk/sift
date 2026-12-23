package cn.sift.service.impl;

import cn.sift.common.Core;
import cn.sift.common.Fail;
import cn.sift.dto.ProblemRequests.*;
import cn.sift.mapper.ProblemMapper;
import cn.sift.service.ProblemService;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class ProblemServiceImpl extends Core implements ProblemService {
  private final ProblemMapper mapper;

  public ProblemServiceImpl(ProblemMapper mapper) {
    this.mapper = mapper;
  }

  boolean frozen() {
    return guest().role() != 2 && mapper.countFrozenContests() > 0;
  }

  @Override
  public Object list(
      String keyword,
      Integer difficulty,
      Integer creatorId,
      Boolean passed,
      List<Integer> tagIds,
      String sort,
      String order,
      Integer contestId) {
    if (contestId != null) contestAccess(contestId);
    return page(
        mapper.problems(
            guest().id(),
            null,
            keyword,
            difficulty,
            creatorId,
            passed,
            tagIds,
            sort,
            order,
            frozen(),
            contestId));
  }

  @Override
  public void contestAccess(int cid) {
    int uid = actor().id();
    var c = required(mapper.authorizedContest(cid, uid));
    allow(c.get("group_id") == null || member(n(c, "group_id"), uid));
  }

  @Override
  public Map<String, Object> visible(int pid, Integer cid) {
    var l =
        mapper.problems(guest().id(), pid, null, null, null, null, null, null, null, frozen(), cid);
    exists(!l.isEmpty());
    return l.getFirst();
  }

  @Override
  public Object detail(int pid) {
    return ok(detailOf(pid, null));
  }

  @Override
  public Map<String, Object> detailOf(int pid, Integer cid) {
    var p = visible(pid, cid);
    var doc = decode(read(required(mapper.findDescription(pid)).get("desc_path")));
    for (String field :
        List.of("statement", "inputFormat", "outputFormat", "constraints", "samples", "tagIds"))
      p.put(field, doc.get(field));
    int uid = guest().id();
    p.put("canSubmit", uid > 0 && ready(pid));
    var rights = mapper.listAccessContests(pid, uid);
    p.put("accessContestIds", rights.stream().map(x -> x.get("id")).toList());
    var modes = new ArrayList<String>();
    if (uid > 0 && ready(pid)) {
      modes.add("PRACTICE");
      if (rights.stream().anyMatch(x -> yes(x.get("running")))) modes.add("CONTEST");
      if (mapper.countMakeups(uid, pid) > 0) modes.add("MAKEUP");
    }
    p.put("allowedModes", modes);
    return p;
  }

  @Override
  public boolean ready(int pid) {
    return mapper.countHiddenCases(pid) > 0;
  }

  void unlocked(int pid, boolean author) {
    var p = required(mapper.lockProblem(pid));
    if (author) allow(n(p, "creator") == actor().id());
    check(mapper.countSubmissions(pid) + mapper.countPublishedEntries(pid) == 0);
  }

  @Override
  public void points(int pid, List<Point> data, boolean sample) {
    valid(data != null && !data.isEmpty() && data.size() <= 100);
    var rows = new ArrayList<Map<String, Object>>();
    int i = 0;
    for (Point pt : data) {
      int seq = sample ? ++i : num(pt.seq());
      valid(
          seq > 0
              && seq <= 10000
              && pt.input() != null
              && pt.output() != null
              && pt.input().length() <= 1048576
              && pt.output().length() <= 1048576);
      rows.add(
          map(
              "seq",
              sample ? seq : 10000 + seq,
              "input",
              save(pt.input()),
              "output",
              save(pt.output())));
    }
    mapper.replaceCases(pid, sample, encode(rows));
  }

  @Transactional
  @Override
  public Object create(Write w) {
    return id(createProblem(w));
  }

  @Transactional
  @Override
  public Object write(Integer pid, Write w) {
    return id(saveProblem(pid, w));
  }

  @Override
  @Transactional
  public int createProblem(Write w) {
    return saveProblem(null, w);
  }

  private int saveProblem(Integer pid, Write w) {
    var a = actor();
    text(w.title(), 20);
    text(w.statement(), 100000);
    valid(
        w.difficulty() >= 1
            && w.difficulty() <= 3
            && w.timeMs() > 0
            && w.timeMs() <= 10000
            && w.memoryMb() >= 16
            && w.memoryMb() <= 1024
            && w.tagIds() != null);
    if (pid != null) unlocked(pid, true);
    if (w.isPublic() && (pid == null || !ready(pid)))
      throw new Fail(409, "CASE_REQUIRED", "请先保存私有题，待管理员添加隐藏测试点后再公开");
    pid =
        mapper.saveProblem(
            pid,
            a.id(),
            w.title(),
            save(encode(w)),
            w.isPublic(),
            w.difficulty(),
            w.timeMs(),
            w.memoryMb(),
            encode(w.tagIds()));
    points(pid, w.samples(), true);
    return pid;
  }

  @Override
  public Object delete(int pid) {
    var a = actor();
    allow(mapper.deleteProblem(pid, a.id(), a.role()) == 1);
    return id(pid);
  }

  @Override
  public Object cases(int pid) {
    actor().admin();
    return ok(hidden(pid));
  }

  List<Map<String, Object>> hidden(int pid) {
    return mapper.hiddenCases(pid).stream()
        .map(
            r ->
                map(
                    "seq",
                    r.get("seq"),
                    "input",
                    read(r.get("input_path")),
                    "output",
                    read(r.get("output_path"))))
        .toList();
  }

  @Transactional
  @Override
  public Object replace(int pid, Cases c) {
    actor().admin();
    unlocked(pid, false);
    points(pid, c.cases(), false);
    audit("CASES", pid, "替换隐藏点");
    return id(pid);
  }

  @Override
  public Object tags() {
    return ok(mapper.listTags());
  }

  @Transactional
  @Override
  public Object add(Tag t) {
    actor().admin();
    mapper.insertTag(text(t.title(), 20));
    return id(last());
  }

  @Override
  public Object rename(int tag, Tag t) {
    actor().admin();
    exists(mapper.updateTag(text(t.title(), 20), tag) == 1);
    return id(tag);
  }

  @Override
  public Object drop(int tag) {
    actor().admin();
    mapper.deleteTag(tag);
    return id(tag);
  }

  @Override
  public Object tutorials(int pid) {
    visible(pid, null);
    var l = mapper.listTutorials(pid);
    l.forEach(t -> t.put("body", read(t.remove("tutorial_path"))));
    return page(l);
  }

  @Transactional
  @Override
  public Object post(int pid, Body b) {
    visible(pid, null);
    mapper.insertTutorial(pid, actor().id(), save(text(b.body(), 50000)));
    return id(last());
  }

  @Transactional
  @Override
  public Object edit(int tid, Body b) {
    visible(n(required(mapper.tutorialProblem(tid)), "problem_id"), null);
    allow(mapper.updateTutorial(save(text(b.body(), 50000)), tid, actor().id()) == 1);
    return id(tid);
  }

  @Override
  public Object hide(int tid) {
    var a = actor();
    allow(mapper.deleteTutorial(tid, a.id(), a.role()) == 1);
    return id(tid);
  }

  @Override
  public Object makeups(Integer contestId, Boolean done, Integer difficulty, List<Integer> tagIds) {
    var l = mapper.listMakeups(actor().id(), contestId, difficulty);
    if (tagIds != null)
      l.removeIf(r -> !mapper.tagIds(nullableInt(r.get("problemId"))).containsAll(tagIds));
    long d = l.stream().filter(r -> yes(r.get("done"))).count();
    int size = l.size();
    if (done != null) l.removeIf(r -> yes(r.get("done")) != done);
    return page(
        l,
        map("doneCount", d, "requiredCount", size, "rate", size == 0 ? null : (double) d / size));
  }
}
