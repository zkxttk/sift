package cn.sift.mapper;

import java.util.List;
import java.util.Map;
import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Param;

@Mapper
public interface SubmissionMapper {
  int rejudge(@Param("sid") Integer sid, @Param("cid") Integer cid);

  int submitCode(
      @Param("uid") Integer uid,
      @Param("pid") Integer pid,
      @Param("cid") Integer cid,
      @Param("sourceKey") String sourceKey,
      @Param("lang") Integer lang,
      @Param("kind") String kind,
      @Param("mid") Integer mid,
      @Param("requestId") String requestId,
      @Param("eligible") boolean eligible);

  Map<String, Object> lockUser(@Param("userId") Integer userId);

  List<Map<String, Object>> findDuplicate(
      @Param("userId") Integer userId, @Param("requestId") String requestId);

  List<Map<String, Object>> lockMembership(@Param("userId") Integer userId);

  Map<String, Object> lockProblem(@Param("problemId") Integer problemId);

  List<Map<String, Object>> listSubmissions(
      @Param("userId") Integer userId,
      @Param("problemId") Integer problemId,
      @Param("contestId") Integer contestId,
      @Param("kind") String kind,
      @Param("status") Integer status,
      @Param("language") Integer language);

  Map<String, Object> findSubmission(@Param("submissionId") Integer submissionId);

  Map<String, Object> sourceKey(@Param("submissionId") Integer submissionId);

  Map<String, Object> findContest(@Param("submissionId") Integer submissionId);

  List<Integer> contestSubmissions(@Param("contestId") Integer contestId);

  int invalidateSettlement(@Param("contestId") Integer contestId);
}
