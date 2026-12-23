package cn.sift.service.impl;

import cn.sift.common.Core;
import cn.sift.common.Fail;
import cn.sift.dto.StatsFilter;
import cn.sift.mapper.StatsMapper;
import cn.sift.mapper.TeamMapper;
import cn.sift.service.ContestService;
import cn.sift.service.ProblemService;
import cn.sift.service.StatsService;
import java.sql.Timestamp;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.util.List;
import java.util.Map;
import java.util.Set;
import org.springframework.stereotype.Service;

@Service
public class StatsServiceImpl extends Core implements StatsService {
  private final StatsMapper mapper;
  private final TeamMapper teamMapper;
  private final ContestService contests;
  private final ProblemService problems;

  public StatsServiceImpl(
      StatsMapper mapper, TeamMapper teamMapper, ContestService contests, ProblemService problems) {
    this.mapper = mapper;
    this.teamMapper = teamMapper;
    this.contests = contests;
    this.problems = problems;
  }

  // Membership periods, including those with zero solved problems, determine the daily denominator.
  List<Map<String, Object>> dailyPoints(int gid, Instant from, Instant to) {
    LocalDate end =
        (to == null ? clock.instant() : to.minusMillis(1)).atZone(ZoneOffset.UTC).toLocalDate();
    LocalDate begin = from == null ? end.minusDays(29) : from.atZone(ZoneOffset.UTC).toLocalDate();
    valid(!begin.isAfter(end) && begin.plusDays(999).isAfter(end));
    return mapper.dailyPoints(begin, end, gid);
  }

  @Override
  public Object stats(
      String subject,
      int id,
      Instant from,
      Instant to,
      Integer contestId,
      Integer difficulty,
      List<Integer> tagIds,
      String keyword) {
    var a = actor();
    valid(from == null || to == null || from.isBefore(to));
    publicStats();
    var extra = map();
    switch (subject) {
      case "users" -> {
        allow(a.id() == id || a.role() == 2);
        extra.put("makeup", required(mapper.makeupTotals(id)));
      }
      case "teams" -> {
        allow(member(id, a.id()) || a.role() == 2);
        extra.put("members", teamMapper.members(id));
        extra.put(
            "teamContests",
            mapper.teamContests(
                id,
                from == null ? Timestamp.valueOf("1000-01-01 00:00:00") : Timestamp.from(from),
                to == null ? Timestamp.valueOf("9999-12-31 00:00:00") : Timestamp.from(to)));
        extra.put("dailyPoints", dailyPoints(id, from, to));
      }
      case "problems" -> {
        problems.visible(id, null);
      }
      case "contests" -> {
        var c = contests.get(id, false);
        check(Set.of("RUNNING", "ENDED", "ARCHIVED").contains(c.get("phase")));
        extra.put("ranking", required(mapper.contestTotals(id)));
      }
      default -> throw new Fail(404, "NOT_FOUND", "统计类型不存在");
    }
    ;
    var filter = new StatsFilter(subject, id, keyword, from, to, contestId, difficulty, tagIds);
    var sets = mapper.statistics(filter, encode(tagIds == null ? List.of() : tagIds));
    extra.put("totals", sets.get(0).getFirst());
    extra.put("languages", sets.get(1));
    extra.put("difficulty", sets.get(2));
    extra.put("tags", sets.get(3));
    var daily = sets.get(4);
    extra.put(
        "series",
        List.of(
            map(
                "key",
                "提交",
                "points",
                daily.stream()
                    .map(row -> map("label", row.get("label"), "value", row.get("submissions")))
                    .toList()),
            map(
                "key",
                "通过",
                "points",
                daily.stream()
                    .map(row -> map("label", row.get("label"), "value", row.get("accepted")))
                    .toList())));
    return page(sets.get(5), extra);
  }
}
