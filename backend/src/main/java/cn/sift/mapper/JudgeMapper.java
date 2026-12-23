package cn.sift.mapper;

import java.util.List;
import java.util.Map;
import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Param;

@Mapper
public interface JudgeMapper {
  void finishJob(
      @Param("sid") Integer sid,
      @Param("version") Integer version,
      @Param("attempt") Integer attempt,
      @Param("node") Integer node,
      @Param("verdict") Integer verdict,
      @Param("cases") String cases);

  Map<String, Object> claimJob(@Param("nodeName") String nodeName);

  int updateHeartbeat(@Param("online") boolean online);

  int insertOfflineAlert();

  int renewLease(
      @Param("submissionId") Integer submissionId,
      @Param("version") Integer version,
      @Param("attempt") Integer attempt,
      @Param("nodeId") Integer nodeId);

  int recoverExpiredJobs();

  List<Map<String, Object>> listCases(@Param("problemId") Integer problemId);
}
