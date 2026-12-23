package cn.sift.mapper;

import java.util.List;
import java.util.Map;
import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Param;

@Mapper
public interface TeamMapper {
  int reviewApplication(
      @Param("state") String state,
      @Param("actor") Integer actor,
      @Param("aid") Integer aid,
      @Param("gid") Integer gid);

  void joinTeam(
      @Param("gid") Integer gid, @Param("uid") Integer uid, @Param("actor") Integer actor);

  List<Map<String, Object>> searchStudents(
      @Param("unassigned") boolean unassigned, @Param("keyword") String keyword);

  List<Map<String, Object>> searchTeachers(@Param("keyword") String keyword);

  int insertTeam(@Param("name") String name, @Param("captainId") Integer captainId);

  int renameTeam(
      @Param("name") String name,
      @Param("groupId") Integer groupId,
      @Param("captainId") Integer captainId);

  Map<String, Object> lockCaptain(@Param("groupId") Integer groupId);

  Map<String, Object> lockStudent(@Param("userId") Integer userId);

  int countActiveMembers(@Param("groupId") Integer groupId);

  Map<String, Object> lockActiveTeam(@Param("groupId") Integer groupId);

  int insertApplication(@Param("groupId") Integer groupId, @Param("userId") Integer userId);

  List<Map<String, Object>> pendingApplications(@Param("groupId") Integer groupId);

  Map<String, Object> findApplicant(
      @Param("applicationId") Integer applicationId, @Param("groupId") Integer groupId);

  int countEligibleTeachers(@Param("teacherId") Integer teacherId);

  int transferCaptain(@Param("teacherId") Integer teacherId, @Param("groupId") Integer groupId);

  int countUnfinishedContests(@Param("groupId") Integer groupId);

  Map<String, Object> lockMember(
      @Param("userId") Integer userId, @Param("groupId") Integer groupId);

  Map<String, Object> lockTeam(@Param("groupId") Integer groupId);

  int endMembership(@Param("userId") Integer userId, @Param("groupId") Integer groupId);

  int deleteMemberDrafts(@Param("groupId") Integer groupId, @Param("userId") Integer userId);

  List<Integer> memberIds(@Param("groupId") Integer groupId);

  int closeTeamApplications(@Param("groupId") Integer groupId);

  int deleteTeamDrafts(@Param("groupId") Integer groupId);

  int deleteTeam(@Param("groupId") Integer groupId);

  List<Map<String, Object>> teams(@Param("keyword") String keyword);

  List<Map<String, Object>> members(@Param("gid") int gid);
}
