package cn.sift.service;

import java.time.Instant;
import java.util.List;

public interface StatsService {
  Object stats(
      String subject,
      int id,
      Instant from,
      Instant to,
      Integer contestId,
      Integer difficulty,
      List<Integer> tagIds,
      String keyword);
}
