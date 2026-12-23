package cn.sift.service.impl;

import cn.sift.RatingPolicy;
import cn.sift.common.Core;
import cn.sift.mapper.ScoringMapper;
import java.util.Map;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;

@Service
public class ScoringService extends Core {
  private final ScoringMapper mapper;

  public ScoringService(ScoringMapper mapper) {
    this.mapper = mapper;
  }

  void refresh(int cid) {
    for (int pid : mapper.problemIds(cid)) refreshProblem(pid, cid);
  }

  void refreshProblem(int pid, int cid) {
    mapper.refreshStats(pid, cid);
  }

  Map<String, Object> live(int cid, boolean frozen) {
    var board = mapper.board(cid);
    var cells = mapper.listCells(cid);
    var grouped =
        cells.stream().collect(java.util.stream.Collectors.groupingBy(x -> n(x, "userId")));
    board.forEach(r -> r.put("cells", grouped.get(n(r, "userId"))));
    var meta = required(mapper.boardMetadata(frozen, cid));
    meta.put("rows", board);
    meta.put("frozen", frozen);
    return meta;
  }

  void freeze(int cid) {
    var c = required(mapper.lockFreezeState(cid));
    if (yes(c.get("needed"))) mapper.saveSnapshot(encode(live(cid, true)), cid);
  }

  Object board(int cid, boolean admin) {
    freeze(cid);
    if (!admin) {
      var l = mapper.frozenBoard(cid);
      if (!l.isEmpty()) return decode(l.getFirst().get("snapshot").toString());
    }
    return live(cid, false);
  }

  void started() {
    mapper.captureRatings();
  }

  @Scheduled(fixedDelay = 5000)
  void sweep() {
    tx.executeWithoutResult(t -> started());
    for (int cid : mapper.pendingContests()) {
      try {
        tx.executeWithoutResult(
            t -> {
              freeze(cid);
              settle(cid);
            });
      } catch (Exception e) {
        System.err.println(
            "结算重试 #"
                + cid
                + " "
                + e.getClass().getSimpleName()
                + " "
                + (e.getCause() instanceof java.sql.SQLException x ? x.getErrorCode() : ""));
      }
    }
  }

  void settle(int cid) {
    var c = required(mapper.lockSettlement(cid));
    if (!yes(c.get("ready")) || mapper.countUnfinished(cid) > 0) return;
    started();
    int version = n(c, "final_version") + 1;
    var results = mapper.listResults(cid);
    for (var r : results) {
      boolean invalid = "INVALID".equals(r.get("state"));
      if (invalid) r.put("positionNo", null);
      String reason =
          !yes(c.get("is_rated"))
              ? "UNRATED"
              : invalid
                  ? "INVALID"
                  : r.get("rating") == null
                      ? "NON_STUDENT"
                      : c.get("rating_limit") != null && n(r, "rating") > 1600
                          ? "OVER_LIMIT"
                          : !yes(r.get("submitted")) ? "NO_SUBMISSION" : "RATED";
      r.put("reason", reason);
    }
    var pool = results.stream().filter(r -> "RATED".equals(r.get("reason"))).toList();
    int[] ratings = pool.stream().mapToInt(r -> n(r, "rating")).toArray();
    double[] ranks =
        pool.stream()
            .mapToDouble(
                r ->
                    1
                        + pool.stream().filter(o -> n(o, "positionNo") < n(r, "positionNo")).count()
                        + (pool.stream()
                                    .filter(o -> n(o, "positionNo") == n(r, "positionNo"))
                                    .count()
                                - 1)
                            * 0.5)
            .toArray();
    int[] deltas = RatingPolicy.deltas(ratings, ranks);
    for (int i = 0; i < pool.size(); i++) {
      pool.get(i).put("delta", deltas[i]);
      if (pool.size() < 2) pool.get(i).put("reason", "TOO_FEW");
    }
    mapper.finalizeContest(cid, version, encode(results));
  }
}
