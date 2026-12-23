package cn.sift.dto;

import java.util.UUID;

public final class InboxRequests {
  private InboxRequests() {}

  public record Announcement(UUID requestId, String content) {}

  public record Pause(boolean paused, String reason) {}
}
