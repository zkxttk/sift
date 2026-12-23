package cn.sift.dto;

public final class AccountRequests {
  private AccountRequests() {}

  public record User(
      String username,
      String password,
      String name,
      String nickname,
      String stuId,
      String school,
      String teacherId,
      Integer role) {}

  public record Login(String identifier, String password) {}

  public record Password(String oldPassword, String newPassword) {}

  public record Profile(String nickname, String profile) {}

  public record State(int status, String reason) {}

  public record UserPatch(String name, String nickname, String profile, String school) {}

  public record Role(Integer role, String school, String teacherId, String stuId, String reason) {}
}
