package cn.sift.common;

import static cn.sift.common.Core.*;

import java.util.Arrays;
import java.util.UUID;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

@RestControllerAdvice
class Errors {
  @ExceptionHandler(Exception.class)
  ResponseEntity<?> error(Exception e) {
    Fail f =
        switch (e) {
          case Fail x -> x;
          case org.springframework.dao.DataAccessException x
              when x.getMostSpecificCause() instanceof java.sql.SQLException sql
                  && "45000".equals(sql.getSQLState()) ->
              new Fail(409, "STATE_CONFLICT", "当前数据状态不允许该操作");
          case DuplicateKeyException x -> new Fail(409, "DUPLICATE", "该记录已存在");
          case org.springframework.web.multipart.MaxUploadSizeExceededException x ->
              new Fail(413, "TOO_LARGE", "文件过大");
          case DataIntegrityViolationException x -> new Fail(409, "STATE_CONFLICT", "数据冲突，请检查关联记录");
          case org.springframework.web.servlet.resource.NoResourceFoundException x ->
              new Fail(404, "NOT_FOUND", "资源不存在");
          case org.springframework.web.servlet.NoHandlerFoundException x ->
              new Fail(404, "NOT_FOUND", "资源不存在");
          case IllegalArgumentException x -> new Fail(400, "INVALID_FIELD", "输入格式有误");
          case org.springframework.web.ErrorResponse x ->
              new Fail(x.getStatusCode().value(), "INVALID_FIELD", "请求格式有误");
          default -> new Fail(500, "INTERNAL", "服务暂时不可用");
        };
    String trace = UUID.randomUUID().toString();
    if (f.status == 500)
      System.err.println(
          trace
              + " "
              + e.getClass()
              + " "
              + Arrays.stream(e.getStackTrace())
                  .filter(t -> t.getClassName().startsWith("cn.sift"))
                  .findFirst());
    return ResponseEntity.status(f.status)
        .body(map("code", f.code, "message", f.getMessage(), "data", f.data(), "traceId", trace));
  }
}
