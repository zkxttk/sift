package cn.sift.mapper;

import java.util.List;
import java.util.Map;
import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Param;

@Mapper
public interface ProblemMapper {
  void replaceCases(
      @Param("pid") Integer pid, @Param("sample") boolean sample, @Param("points") String points);

  int saveProblem(
      @Param("pid") Integer pid,
      @Param("creator") Integer creator,
      @Param("title") String title,
      @Param("path") String path,
      @Param("published") boolean published,
      @Param("difficulty") Integer difficulty,
      @Param("timeMs") Integer timeMs,
      @Param("memoryMb") Integer memoryMb,
      @Param("tags") String tags);

  int countFrozenContests();

  Map<String, Object> authorizedContest(
      @Param("contestId") Integer contestId, @Param("userId") Integer userId);

  Map<String, Object> findDescription(@Param("problemId") Integer problemId);

  List<Map<String, Object>> listAccessContests(
      @Param("problemId") Integer problemId, @Param("userId") Integer userId);

  int countMakeups(@Param("userId") Integer userId, @Param("problemId") Integer problemId);

  int countHiddenCases(@Param("problemId") Integer problemId);

  Map<String, Object> lockProblem(@Param("problemId") Integer problemId);

  int countSubmissions(@Param("problemId") Integer problemId);

  int countPublishedEntries(@Param("problemId") Integer problemId);

  int deleteProblem(
      @Param("problemId") Integer problemId,
      @Param("userId") Integer userId,
      @Param("role") Integer role);

  List<Map<String, Object>> hiddenCases(@Param("problemId") Integer problemId);

  List<Map<String, Object>> listTags();

  int insertTag(@Param("title") String title);

  int updateTag(@Param("title") String title, @Param("tagId") Integer tagId);

  int deleteTag(@Param("tagId") Integer tagId);

  List<Map<String, Object>> listTutorials(@Param("problemId") Integer problemId);

  int insertTutorial(
      @Param("problemId") Integer problemId,
      @Param("userId") Integer userId,
      @Param("bodyKey") String bodyKey);

  Map<String, Object> tutorialProblem(@Param("tutorialId") Integer tutorialId);

  int updateTutorial(
      @Param("bodyKey") String bodyKey,
      @Param("tutorialId") Integer tutorialId,
      @Param("userId") Integer userId);

  int deleteTutorial(
      @Param("tutorialId") Integer tutorialId,
      @Param("userId") Integer userId,
      @Param("role") Integer role);

  List<Map<String, Object>> listMakeups(
      @Param("userId") Integer userId,
      @Param("contestId") Integer contestId,
      @Param("difficulty") Integer difficulty);

  List<Integer> tagIds(@Param("problemId") Integer problemId);

  List<Map<String, Object>> problems(
      @Param("uid") int uid,
      @Param("pid") Integer pid,
      @Param("keyword") String keyword,
      @Param("difficulty") Integer difficulty,
      @Param("creatorId") Integer creatorId,
      @Param("passed") Boolean passed,
      @Param("tagIds") List<Integer> tagIds,
      @Param("sort") String sort,
      @Param("order") String order,
      @Param("frozen") boolean frozen,
      @Param("contestId") Integer contestId);
}
