package cn.sift.common;

import static cn.sift.common.Core.*;

public class Fail extends RuntimeException {
  final int status;
  public final String code;
  private Object data;

  public Fail withData(Object value) {
    this.data = value;
    return this;
  }

  Object data() {
    return data;
  }

  public Fail(int status, String code, String message) {
    super(message);
    this.status = status;
    this.code = code;
  }
}
