package cn.sift.service.impl;

import static java.nio.charset.StandardCharsets.UTF_8;

import cn.sift.common.Core;
import cn.sift.common.Fail;
import cn.sift.dto.AccountRequests;
import cn.sift.dto.ProblemRequests;
import cn.sift.mapper.ExchangeMapper;
import cn.sift.service.AccountService;
import cn.sift.service.ContestService;
import cn.sift.service.ExchangeService;
import cn.sift.service.ProblemService;
import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.StringJoiner;
import java.util.TreeSet;
import java.util.zip.*;
import org.apache.poi.ss.usermodel.*;
import org.apache.poi.xssf.usermodel.XSSFWorkbook;
import org.springframework.http.ResponseEntity;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.multipart.MultipartFile;

@Service
public class ExchangeServiceImpl extends Core implements ExchangeService {
  private final ExchangeMapper mapper;
  private final AccountService accounts;
  private final ProblemService problems;
  private final ContestService contests;
  private final ScoringService scoring;

  public ExchangeServiceImpl(
      ExchangeMapper mapper,
      AccountService accounts,
      ProblemService problems,
      ContestService contests,
      ScoringService scoring) {
    this.mapper = mapper;
    this.accounts = accounts;
    this.problems = problems;
    this.contests = contests;
    this.scoring = scoring;
  }

  static final List<String> STUDENT =
      List.of("username", "stuId", "name", "nickname", "school", "initialPassword");
  static final List<String> PROBLEM =
      List.of(
          "key",
          "title",
          "statement",
          "inputFormat",
          "outputFormat",
          "constraints",
          "difficulty",
          "timeMs",
          "memoryMb",
          "tags",
          "isPublic");
  static final int MAX = 32 * 1024 * 1024;

  ResponseEntity<byte[]> file(byte[] bytes, String name) {
    return ResponseEntity.ok()
        .header("Content-Disposition", "attachment; filename=" + name)
        .header("Content-Type", "application/octet-stream")
        .body(bytes);
  }

  byte[] workbook(List<List<String>> lines) throws IOException {
    try (var book = new XSSFWorkbook();
        var bytes = new ByteArrayOutputStream()) {
      var sheet = book.createSheet("SIFT");
      var style = book.createCellStyle();
      style.setDataFormat(book.createDataFormat().getFormat("@"));
      for (int i = 0; i < lines.getFirst().size(); i++) {
        sheet.setDefaultColumnStyle(i, style);
        sheet.setColumnWidth(i, 4800);
      }
      for (int i = 0; i < lines.size(); i++) {
        var r = sheet.createRow(i);
        var line = lines.get(i);
        for (int j = 0; j < line.size(); j++)
          r.createCell(j, CellType.STRING).setCellValue(line.get(j));
      }
      sheet.createFreezePane(0, 1);
      book.write(bytes);
      return bytes.toByteArray();
    }
  }

  void entry(ZipOutputStream zip, String key, byte[] bytes) throws IOException {
    zip.putNextEntry(new ZipEntry(key));
    zip.write(bytes);
    zip.closeEntry();
  }

  @Override
  public ResponseEntity<byte[]> students() throws IOException {
    allow(actor().role() > 0);
    return file(workbook(List.of(STUDENT)), "students.xlsx");
  }

  @Override
  public ResponseEntity<byte[]> template() throws IOException {
    actor().admin();
    var out = new ByteArrayOutputStream();
    try (var zip = new ZipOutputStream(out)) {
      entry(
          zip,
          "problems.xlsx",
          workbook(
              List.of(
                  PROBLEM,
                  List.of(
                      "sum",
                      "A+B",
                      "读取 a 和 b，输出它们的和。",
                      "两个整数，以空格分隔",
                      "一个整数",
                      "-10000 ≤ a, b ≤ 10000",
                      "1",
                      "2000",
                      "512",
                      "",
                      "true"))));
      for (String k : List.of("sum/sample/1", "sum/hidden/1")) {
        entry(zip, k + ".in", (k.contains("sample") ? "1 2\n" : "-9 12\n").getBytes(UTF_8));
        entry(zip, k + ".out", "3\n".getBytes(UTF_8));
      }
    }
    return file(out.toByteArray(), "template.zip");
  }

  Map<String, byte[]> unpack(byte[] input) throws IOException {
    var files = new HashMap<String, byte[]>();
    int remaining = MAX, num = 0;
    try (var zip = new ZipInputStream(new ByteArrayInputStream(input))) {
      ZipEntry e;
      while ((e = zip.getNextEntry()) != null) {
        String key = e.getName();
        valid(
            ++num <= 2000
                && !key.startsWith("/")
                && !key.contains("..")
                && !key.contains("\\")
                && !key.contains(":"));
        byte[] body = zip.readNBytes(remaining + 1);
        remaining -= body.length;
        if (remaining < 0) throw new Fail(413, "TOO_LARGE", "压缩包展开过大");
        if (!e.isDirectory()) valid(files.put(key, body) == null);
      }
    }
    return files;
  }

  List<String> cells(Row row, int size) {
    var fields = new ArrayList<String>();
    var format = new DataFormatter(Locale.ROOT);
    for (int i = 0; i < size; i++) {
      Cell cell = row.getCell(i);
      valid(cell == null || cell.getCellType() != CellType.FORMULA);
      fields.add(format.formatCellValue(cell));
    }
    return fields;
  }

  @Override
  public Object upload(MultipartFile file) {
    boolean students = req.getRequestURI().endsWith("students/import");
    var a = actor();
    allow(students ? a.role() > 0 : a.role() == 2);
    var header = students ? STUDENT : PROBLEM;
    var errors = new ArrayList<>();
    int total = 0;
    try {
      var files = students ? Map.<String, byte[]>of() : unpack(file.getBytes());
      byte[] xlsx = students ? file.getBytes() : files.get("problems.xlsx");
      valid(xlsx != null);
      unpack(xlsx);
      try (var book = new XSSFWorkbook(new ByteArrayInputStream(xlsx))) {
        Sheet s = book.getSheetAt(0);
        valid(s.getLastRowNum() <= 1000 && cells(s.getRow(0), header.size()).equals(header));
        var keys = new HashSet<String>();
        for (int i = 1; i <= s.getLastRowNum(); i++) {
          Row row = s.getRow(i);
          if (row == null) continue;
          String field = header.getFirst();
          try {
            var v = cells(row, header.size());
            String k = v.getFirst();
            for (int j = 0; j < header.size(); j++)
              if (v.get(j).isBlank() && (students || !List.of(3, 4, 5, 9).contains(j))) {
                field = header.get(j);
                throw new Fail(400, "INVALID_FIELD", "不能为空");
              }
            valid(keys.add(k.toLowerCase(Locale.ROOT)));
            if (students) {
              field = "stuId";
              var u =
                  new AccountRequests.User(
                      k, v.get(5), v.get(2), v.get(3), v.get(1), v.get(4), null, 0);
              tx.executeWithoutResult(t -> accounts.create(u, 0));
            } else {
              valid(k.matches("[a-zA-Z0-9_]{1,64}"));
              field = "cases";
              var samples = points(files, k + "/sample/");
              var hidden = points(files, k + "/hidden/");
              field = "tags";
              var tags = new ArrayList<Integer>();
              if (!v.get(9).isBlank())
                for (var name : v.get(9).split(","))
                  tags.add(n(required(mapper.findTag(name.strip())), "id"));
              field = "problem";
              var w =
                  new ProblemRequests.Write(
                      v.get(1),
                      v.get(2),
                      v.get(3),
                      v.get(4),
                      v.get(5),
                      samples,
                      num(v.get(6)),
                      num(v.get(7)),
                      num(v.get(8)),
                      tags,
                      false);
              valid(Set.of("true", "false", "1", "0").contains(v.get(10).toLowerCase(Locale.ROOT)));
              tx.executeWithoutResult(
                  t -> {
                    check(mapper.countDuplicateProblems(a.id(), w.title()) == 0);
                    int pid = problems.createProblem(w);
                    problems.points(pid, hidden, false);
                    mapper.finishImport(
                        pid, a.id(), Boolean.parseBoolean(v.get(10)) || "1".equals(v.get(10)));
                  });
            }
            total++;
          } catch (RuntimeException e) {
            errors.add(
                map(
                    "row",
                    i + 1,
                    "field",
                    field,
                    "reason",
                    e instanceof Fail ? e.getMessage() : "字段格式或关联数据有误"));
          }
        }
      }
    } catch (Fail f) {
      throw f;
    } catch (Exception e) {
      throw new Fail(400, "INVALID_FIELD", "文件损坏或不符合模板");
    }
    return ok(map("successCount", total, "errors", errors));
  }

  List<ProblemRequests.Point> points(Map<String, byte[]> files, String prefix) {
    var ids = new TreeSet<Integer>();
    for (String k : files.keySet())
      if (k.startsWith(prefix)) {
        String tail = k.substring(prefix.length());
        valid(tail.matches("[1-9][0-9]{0,3}\\.(in|out)"));
        ids.add(num(tail.split("\\.")[0]));
      }
    valid(!ids.isEmpty());
    var out = new ArrayList<ProblemRequests.Point>();
    for (int i : ids) {
      var a = files.get(prefix + i + ".in");
      var b = files.get(prefix + i + ".out");
      if (a == null || b == null) throw new Fail(400, "INVALID_FIELD", "缺少成对的输入或输出文件 #" + i);
      out.add(new ProblemRequests.Point(i, new String(a, UTF_8), new String(b, UTF_8)));
    }
    return out;
  }

  @Override
  public ResponseEntity<byte[]> export(List<Integer> ids, boolean includeCases) throws IOException {
    actor().admin();
    valid(!ids.isEmpty() && ids.size() <= 100);
    var lines = new ArrayList<List<String>>();
    lines.add(PROBLEM);
    var out = new ByteArrayOutputStream();
    int total = 0;
    try (var zip = new ZipOutputStream(out)) {
      for (int pid : ids) {
        var p = required(mapper.exportProblem(pid, actor().id()));
        var doc = decode(read(p.get("desc_path")));
        String k = "p" + pid;
        var tags = mapper.listTags(pid);
        lines.add(
            List.of(
                k,
                p.get("title").toString(),
                doc.path("statement").asText(),
                doc.path("inputFormat").asText(""),
                doc.path("outputFormat").asText(""),
                doc.path("constraints").asText(""),
                p.get("difficulty").toString(),
                p.get("time_ms").toString(),
                p.get("memory_mb").toString(),
                String.join(",", tags),
                String.valueOf(yes(p.get("is_public")))));
        for (var r : mapper.listCases(pid, includeCases)) {
          boolean sample = yes(r.get("is_sample"));
          String base =
              k + (sample ? "/sample/" : "/hidden/") + (n(r, "seq") - (sample ? 0 : 10000));
          for (String ext : List.of("in", "out")) {
            byte[] bytes = read(r.get(ext + "put_path")).getBytes(UTF_8);
            total += bytes.length;
            valid(total <= MAX);
            entry(zip, base + "." + ext, bytes);
          }
        }
      }
      entry(zip, "problems.xlsx", workbook(lines));
    }
    return file(out.toByteArray(), "problems.zip");
  }

  @Transactional
  @Override
  public ResponseEntity<byte[]> ranking(int cid, String format) throws IOException {
    var c = contests.get(cid, true);
    check(!Set.of("CANCELLED", "DRAFT").contains(c.get("state")));
    boolean privileged = actor().role() == 2 || captain(n(c, "groupId"), actor().id());
    var board = decode(encode(scoring.board(cid, actor().role() == 2)));
    var lines = new ArrayList<List<String>>();
    var header = new ArrayList<>(List.of("名次", privileged ? "学号" : "用户号", "昵称"));
    for (var r : contests.entries(cid)) header.add("题 " + r.get("seq"));
    header.addAll(List.of("通过", "罚时", "评分变化"));
    lines.add(header);
    for (var r : board.path("rows")) {
      int uid = r.path("userId").asInt();
      var student = required(mapper.exportRating(uid, cid));
      var line =
          new ArrayList<>(
              List.of(
                  r.path("rank").asText(),
                  privileged ? Objects.toString(student.get("stu_id"), "") : String.valueOf(uid),
                  r.path("nickname").asText()));
      for (var x : r.path("cells"))
        line.add(
            x.path("passed").asBoolean() || x.path("passed").asInt() == 1
                ? "+" + x.path("firstMinute").asText()
                : "-" + x.path("attempts").asText());
      line.add(r.path("solved").asText());
      line.add(r.path("penalty").asText());
      line.add(
          c.get("finalizedAt") == null ? "" : Objects.toString(student.get("rating_deta"), ""));
      lines.add(line);
    }
    if (format.equals("xlsx")) return file(workbook(lines), "board.xlsx");
    valid(format.equals("csv"));
    var csv = new StringBuilder("\ufeff");
    for (var line : lines) {
      var escaped = new StringJoiner(",");
      for (var v : line)
        escaped.add(
            "\""
                + (v.stripLeading().matches("(?s)^[=+@-].*") ? "'" : "")
                + v.replace("\"", "\"\"")
                + "\"");
      csv.append(escaped).append("\r\n");
    }
    return file(csv.toString().getBytes(UTF_8), "board.csv");
  }
}
