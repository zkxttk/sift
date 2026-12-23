package cn.sift.dto;

import java.time.Instant;
import java.util.List;

public final class ContestRequests {
  private ContestRequests() {}

  public record Entry(int problemId, int seq, String title) {}

  public record Write(
      String title,
      String description,
      Integer groupId,
      String visibility,
      int frozenTime,
      Instant registerBeginTime,
      Instant registerEndTime,
      Instant contestBeginTime,
      Instant contestEndTime,
      List<Integer> languages,
      boolean makeupOpen,
      List<Entry> problems) {}

  public record Action(String action, String reason) {}

  public record Rating(boolean isRated, Integer ratingLimit) {}

  public record Decision(String state, String reason) {}

  public record Invite(List<Integer> userIds) {}
}
