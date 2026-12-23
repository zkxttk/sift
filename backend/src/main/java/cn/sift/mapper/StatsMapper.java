package cn.sift.mapper;

import cn.sift.dto.StatsFilter;
import java.sql.Timestamp;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Param;

@Mapper
public interface StatsMapper {
  List<List<Map<String, Object>>> statistics(
      @Param("filter") StatsFilter filter, @Param("tags") String tags);

  List<Map<String, Object>> dailyPoints(
      @Param("begin") LocalDate begin,
      @Param("end") LocalDate end,
      @Param("groupId") Integer groupId);

  Map<String, Object> makeupTotals(@Param("userId") Integer userId);

  List<Map<String, Object>> teamContests(
      @Param("groupId") Integer groupId, @Param("from") Timestamp from, @Param("to") Timestamp to);

  Map<String, Object> contestTotals(@Param("contestId") Integer contestId);
}
