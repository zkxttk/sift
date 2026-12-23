package cn.sift.service;

import cn.sift.dto.ContestRequests.*;
import java.util.List;
import java.util.Map;

public interface ContestService {
  Object list(Map<String, String> args);

  Object detail(int cid);

  Object create(Write w);

  Object write(Integer cid, Write w);

  Object delete(int cid);

  Object rating(int cid, Rating r);

  Object action(int cid, Action action);

  Object register(int cid);

  Object registrations(int cid);

  Object invite(int cid, Invite i);

  Object decide(int cid, int uid, Decision d);

  Object problems(int cid);

  Object problem(int cid, int pid);

  Object board(int cid);

  Object ratings();

  List<Map<String, Object>> entries(int cid);

  Map<String, Object> get(int cid, boolean lock);
}
