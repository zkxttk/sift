package cn.sift.service.impl;

import cn.sift.common.Core;
import cn.sift.common.Fail;
import cn.sift.dto.TeamRequests.*;
import cn.sift.mapper.TeamMapper;
import cn.sift.service.TeamService;
import java.util.List;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class TeamServiceImpl extends Core implements TeamService {
  private final TeamMapper mapper;

  public TeamServiceImpl(TeamMapper mapper) {
    this.mapper = mapper;
  }

  @Override
  public Object list(String keyword) {
    actor();
    return page(mapper.teams(keyword));
  }

  @Override
  public Object team(int gid) {
    actor();
    return ok(
        mapper.teams("").stream()
            .filter(r -> n(r, "id") == gid)
            .findFirst()
            .orElseThrow(() -> new Fail(404, "NOT_FOUND", "团队不存在")));
  }

  @Override
  public Object students(String keyword, boolean unassigned) {
    allow(actor().role() > 0);
    return page(mapper.searchStudents(unassigned, keyword));
  }

  @Override
  public Object teachers(String keyword) {
    allow(actor().role() > 0);
    return page(mapper.searchTeachers(keyword));
  }

  @Transactional
  @Override
  public Object create(Team t) {
    var a = actor();
    a.require(1);
    mapper.insertTeam(text(t.name(), 40), a.id());
    int gid = last();
    join(gid, t.studentIds(), null);
    return id(gid);
  }

  @Override
  public Object rename(int gid, Team t) {
    allow(mapper.renameTeam(text(t.name(), 40), gid, actor().id()) == 1);
    return id(gid);
  }

  void lock(int gid) {
    allow(n(required(mapper.lockCaptain(gid)), "captain_id") == actor().id());
  }

  void student(int uid) {
    var s = required(mapper.lockStudent(uid));
    if (s.get("group_id") != null || n(s, "status") == 2)
      throw new Fail(409, "ALREADY_JOINED", "学生不可加入 #" + uid);
  }

  void join(int gid, List<Integer> ids, Integer aid) {
    valid(ids != null && ids.size() <= 399 && ids.stream().distinct().count() == ids.size());
    ids.stream().sorted().forEach(this::student);
    lock(gid);
    if (mapper.countActiveMembers(gid) + ids.size() > 399)
      throw new Fail(409, "TEAM_FULL", "团队人数已达上限");
    if (aid != null) review(gid, aid, "APPROVED");
    else {
      int captain = actor().id();
      for (int uid : ids) mapper.joinTeam(gid, uid, captain);
    }
  }

  @Transactional
  @Override
  public Object add(int gid, Team t) {
    allow(captain(gid, actor().id()));
    join(gid, t.studentIds(), null);
    return id(gid);
  }

  @Override
  public Object members(int gid) {
    var a = actor();
    allow(a.role() == 2 || member(gid, a.id()));
    publicStats();
    return page(mapper.members(gid));
  }

  @Transactional
  @Override
  public Object apply(int gid) {
    var a = actor();
    a.require(0);
    student(a.id());
    required(mapper.lockActiveTeam(gid));
    mapper.insertApplication(gid, a.id());
    return id(last());
  }

  @Override
  public Object applications(int gid) {
    allow(captain(gid, actor().id()));
    return page(mapper.pendingApplications(gid));
  }

  void review(int gid, int aid, String state) {
    check(mapper.reviewApplication(state, actor().id(), aid, gid) == 1);
  }

  @Transactional
  @Override
  public Object decide(int gid, int aid, Review r) {
    allow(captain(gid, actor().id()));
    int uid = n(required(mapper.findApplicant(aid, gid)), "user_id");
    if ("APPROVED".equals(r.state())) join(gid, List.of(uid), aid);
    else {
      valid("REJECTED".equals(r.state()));
      lock(gid);
      review(gid, aid, r.state());
    }
    return id(aid);
  }

  @Transactional
  @Override
  public Object transfer(int gid, Transfer t) {
    lock(gid);
    check(mapper.countEligibleTeachers(t.teacherId()) == 1);
    mapper.transferCaptain(t.teacherId(), gid);
    audit("TRANSFER", gid, "新队长 " + t.teacherId());
    return id(gid);
  }

  void idle(int gid) {
    check(mapper.countUnfinishedContests(gid) == 0);
  }

  @Transactional
  @Override
  public Object leave(int gid, int uid) {
    required(mapper.lockMember(uid, gid));
    if (uid != actor().id()) lock(gid);
    else required(mapper.lockTeam(gid));
    idle(gid);
    mapper.endMembership(uid, gid);
    mapper.deleteMemberDrafts(gid, uid);
    notifyUser(uid, "TEAM", UUID.randomUUID(), "已退出团队 #" + gid, gid);
    return id(gid);
  }

  @Transactional
  @Override
  public Object dissolve(int gid) {
    lock(gid);
    idle(gid);
    for (int uid : mapper.memberIds(gid)) leave(gid, uid);
    mapper.closeTeamApplications(gid);
    mapper.deleteTeamDrafts(gid);
    mapper.deleteTeam(gid);
    return id(gid);
  }
}
