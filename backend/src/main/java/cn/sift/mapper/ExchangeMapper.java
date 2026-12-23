package cn.sift.mapper;

import java.util.List;
import java.util.Map;
import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Param;

@Mapper
public interface ExchangeMapper {
  void finishImport(
      @Param("pid") Integer pid,
      @Param("creator") Integer creator,
      @Param("published") boolean published);

  Map<String, Object> findTag(@Param("title") String title);

  int countDuplicateProblems(@Param("creatorId") Integer creatorId, @Param("title") String title);

  Map<String, Object> exportProblem(
      @Param("problemId") Integer problemId, @Param("userId") Integer userId);

  List<String> listTags(@Param("problemId") Integer problemId);

  List<Map<String, Object>> listCases(
      @Param("problemId") Integer problemId, @Param("includeCases") boolean includeCases);

  Map<String, Object> exportRating(
      @Param("userId") Integer userId, @Param("contestId") Integer contestId);
}
