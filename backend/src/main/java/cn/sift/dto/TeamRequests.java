package cn.sift.dto;

import java.util.List;

public final class TeamRequests {
  private TeamRequests() {}

  public record Team(String name, List<Integer> studentIds) {}

  public record Review(String state) {}

  public record Transfer(int teacherId) {}
}
