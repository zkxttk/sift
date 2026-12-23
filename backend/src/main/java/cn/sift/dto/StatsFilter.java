package cn.sift.dto;

import java.time.Instant;
import java.util.List;

public record StatsFilter(
    String subject,
    int id,
    String keyword,
    Instant from,
    Instant to,
    Integer contestId,
    Integer difficulty,
    List<Integer> tagIds) {}
