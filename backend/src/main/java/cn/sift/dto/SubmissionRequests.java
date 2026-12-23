package cn.sift.dto;

import java.util.UUID;

public final class SubmissionRequests {
  private SubmissionRequests() {}

  public record Submit(
      UUID requestId, int problemId, Integer contestId, String kind, Integer lang, String source) {}

  public record Reason(String reason) {}
}
