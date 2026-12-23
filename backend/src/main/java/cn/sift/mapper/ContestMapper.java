package cn.sift.mapper;

import java.sql.Timestamp;
import java.util.List;
import java.util.Map;
import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Param;

@Mapper
public interface ContestMapper {
  int reviewRegistration(
      @Param("state") String state,
      @Param("reason") String reason,
      @Param("cid") Integer cid,
      @Param("uid") Integer uid,
      @Param("admin") boolean admin);

  int publish(@Param("cid") Integer cid, @Param("actor") Integer actor);

  Map<String, Object> findContest(
      @Param("userId") Integer userId,
      @Param("contestId") Integer contestId,
      @Param("lock") boolean lock);

  List<Map<String, Object>> listContests(@Param("userId") Integer userId);

  Map<String, Object> findDescription(@Param("contestId") Integer contestId);

  List<Integer> listLanguages(@Param("contestId") Integer contestId);

  List<Map<String, Object>> listEntries(@Param("contestId") Integer contestId);

  int clearEntries(@Param("contestId") Integer contestId);

  int clearLanguages(@Param("contestId") Integer contestId);

  int insertContest(
      @Param("title") String title,
      @Param("creatorId") Integer creatorId,
      @Param("descriptionKey") String descriptionKey,
      @Param("groupId") Integer groupId,
      @Param("published") boolean published,
      @Param("frozenTime") Integer frozenTime,
      @Param("registerBegin") Timestamp registerBegin,
      @Param("registerEnd") Timestamp registerEnd,
      @Param("contestBegin") Timestamp contestBegin,
      @Param("contestEnd") Timestamp contestEnd);

  int updateContest(
      @Param("title") String title,
      @Param("creatorId") Integer creatorId,
      @Param("descriptionKey") String descriptionKey,
      @Param("groupId") Integer groupId,
      @Param("published") boolean published,
      @Param("frozenTime") Integer frozenTime,
      @Param("registerBegin") Timestamp registerBegin,
      @Param("registerEnd") Timestamp registerEnd,
      @Param("contestBegin") Timestamp contestBegin,
      @Param("contestEnd") Timestamp contestEnd,
      @Param("contestId") Integer contestId);

  int insertLanguage(@Param("contestId") Integer contestId, @Param("language") Integer language);

  Map<String, Object> findAvailableProblem(
      @Param("problemId") Integer problemId, @Param("creatorId") Integer creatorId);

  int insertEntry(
      @Param("contestId") Integer contestId,
      @Param("seq") Integer seq,
      @Param("problemId") Integer problemId,
      @Param("title") String title);

  int deleteDraft(@Param("contestId") Integer contestId);

  int updateRating(
      @Param("rated") boolean rated,
      @Param("ratingLimit") Integer ratingLimit,
      @Param("adminId") Integer adminId,
      @Param("contestId") Integer contestId);

  Map<String, Object> lockTeam(@Param("groupId") Integer groupId);

  int cancel(@Param("contestId") Integer contestId);

  int endEarly(@Param("contestId") Integer contestId);

  int archive(@Param("contestId") Integer contestId);

  int openMakeup(@Param("contestId") Integer contestId);

  Map<String, Object> lockMembership(
      @Param("userId") Integer userId, @Param("groupId") Integer groupId);

  int saveRegistration(
      @Param("userId") Integer userId,
      @Param("contestId") Integer contestId,
      @Param("membershipId") Integer membershipId,
      @Param("state") String state);

  List<Map<String, Object>> listRegistrations(@Param("contestId") Integer contestId);

  int invite(
      @Param("contestId") Integer contestId,
      @Param("userId") Integer userId,
      @Param("groupId") Integer groupId);

  Map<String, Object> lockRegistration(
      @Param("contestId") Integer contestId, @Param("userId") Integer userId);

  Map<String, Object> problemTitle(
      @Param("contestId") Integer contestId, @Param("problemId") Integer problemId);

  List<Map<String, Object>> ratingHistory(@Param("userId") Integer userId);
}
