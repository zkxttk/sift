package cn.sift.mapper;

import java.util.List;
import java.util.Map;
import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Param;

@Mapper
public interface CommonMapper {
  int lastInsertId();

  List<Map<String, Object>> findSessionUser(@Param("userId") Integer userId);

  int insertAudit(
      @Param("actorId") Integer actorId,
      @Param("action") String action,
      @Param("target") String target,
      @Param("detail") String detail);

  int insertMessage(
      @Param("userId") Integer userId,
      @Param("kind") String kind,
      @Param("eventKey") String eventKey,
      @Param("content") String content,
      @Param("targetId") Integer targetId);

  int countMembership(@Param("userId") Integer userId, @Param("groupId") Integer groupId);

  int countCaptain(@Param("groupId") Integer groupId, @Param("userId") Integer userId);

  int countFrozenContests();
}
