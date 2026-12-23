package cn.sift.mapper;

import java.util.List;
import java.util.Map;
import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Param;

@Mapper
public interface ScoringMapper {
  void finalizeContest(
      @Param("cid") Integer cid,
      @Param("version") Integer version,
      @Param("results") String results);

  void refreshStats(@Param("pid") Integer pid, @Param("cid") Integer cid);

  List<Integer> problemIds(@Param("contestId") Integer contestId);

  List<Map<String, Object>> listCells(@Param("contestId") Integer contestId);

  Map<String, Object> boardMetadata(
      @Param("frozen") boolean frozen, @Param("contestId") Integer contestId);

  Map<String, Object> lockFreezeState(@Param("contestId") Integer contestId);

  int saveSnapshot(@Param("snapshot") String snapshot, @Param("contestId") Integer contestId);

  List<Map<String, Object>> frozenBoard(@Param("contestId") Integer contestId);

  int captureRatings();

  List<Integer> pendingContests();

  Map<String, Object> lockSettlement(@Param("contestId") Integer contestId);

  int countUnfinished(@Param("contestId") Integer contestId);

  List<Map<String, Object>> listResults(@Param("contestId") Integer contestId);

  List<Map<String, Object>> board(@Param("cid") int cid);
}
