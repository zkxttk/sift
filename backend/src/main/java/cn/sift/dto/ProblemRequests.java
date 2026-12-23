package cn.sift.dto;

import java.util.List;

public final class ProblemRequests {
  private ProblemRequests() {}

  public record Point(Integer seq, String input, String output) {}

  public record Write(
      String title,
      String statement,
      String inputFormat,
      String outputFormat,
      String constraints,
      List<Point> samples,
      int difficulty,
      int timeMs,
      int memoryMb,
      List<Integer> tagIds,
      boolean isPublic) {}

  public record Cases(List<Point> cases) {}

  public record Tag(String title) {}

  public record Body(String body) {}
}
