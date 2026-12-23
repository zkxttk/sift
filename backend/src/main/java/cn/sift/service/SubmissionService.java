package cn.sift.service;

import cn.sift.dto.SubmissionRequests.*;

public interface SubmissionService {
  Object submit(Submit b);

  Object list(
      Integer userId,
      Integer problemId,
      Integer contestId,
      String kind,
      Integer status,
      Integer lang);

  Object detail(int sid);

  Object source(int sid);

  Object rejudge(int sid, Reason reason);

  Object again(int cid, Reason reason);
}
