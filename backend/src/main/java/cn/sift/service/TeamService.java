package cn.sift.service;

import cn.sift.dto.TeamRequests.*;

public interface TeamService {
  Object list(String keyword);

  Object team(int gid);

  Object students(String keyword, boolean unassigned);

  Object teachers(String keyword);

  Object create(Team t);

  Object rename(int gid, Team t);

  Object add(int gid, Team t);

  Object members(int gid);

  Object apply(int gid);

  Object applications(int gid);

  Object decide(int gid, int aid, Review r);

  Object transfer(int gid, Transfer t);

  Object leave(int gid, int uid);

  Object dissolve(int gid);
}
