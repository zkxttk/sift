package cn.sift.service;

import cn.sift.dto.ProblemRequests.*;
import java.util.List;
import java.util.Map;

public interface ProblemService {
  Object list(
      String keyword,
      Integer difficulty,
      Integer creatorId,
      Boolean passed,
      List<Integer> tagIds,
      String sort,
      String order,
      Integer contestId);

  Object detail(int pid);

  Object create(Write w);

  int createProblem(Write w);

  Object write(Integer pid, Write w);

  Object delete(int pid);

  Object cases(int pid);

  Object replace(int pid, Cases c);

  Object tags();

  Object add(Tag t);

  Object rename(int tag, Tag t);

  Object drop(int tag);

  Object tutorials(int pid);

  Object post(int pid, Body b);

  Object edit(int tid, Body b);

  Object hide(int tid);

  Object makeups(Integer contestId, Boolean done, Integer difficulty, List<Integer> tagIds);

  Map<String, Object> visible(int pid, Integer cid);

  boolean ready(int pid);

  void contestAccess(int cid);

  Map<String, Object> detailOf(int pid, Integer cid);

  void points(int pid, List<Point> data, boolean sample);
}
