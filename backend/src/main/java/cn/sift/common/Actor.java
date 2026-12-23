package cn.sift.common;

import static cn.sift.common.Core.*;

public record Actor(int id, int role, int status) {
  public void require(int r) {
    allow(role == r);
  }

  public void admin() {
    require(2);
  }
}
