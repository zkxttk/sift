package cn.sift;

import static cn.sift.common.Core.map;
import static java.nio.charset.StandardCharsets.UTF_8;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.io.IOException;
import java.net.*;
import java.net.http.*;
import java.time.Duration;
import java.util.Base64;
import java.util.HashMap;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
import org.springframework.web.bind.annotation.*;

@Component
public class JudgeGateway {
  @Value("${JUDGE_URL:}")
  String url;

  @Value("${JUDGE_TOKEN:}")
  String token;

  @Value("${JUDGE_VERIFIED:false}")
  boolean verified;

  @Value("${JUDGE_LANGUAGES:54,62,71}")
  int[] languages;

  @Autowired ObjectMapper json;
  final HttpClient client = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(3)).build();
  volatile boolean probed;

  public record Result(int status, int time, int memory) {}

  String b64(String s) {
    return Base64.getEncoder().encodeToString(s.getBytes(UTF_8));
  }

  JsonNode call(String path, Object payload) throws Exception {
    var b =
        HttpRequest.newBuilder(URI.create(url + path))
            .timeout(Duration.ofSeconds(8))
            .header("X-Auth-Token", token);
    if (payload != null)
      b.header("Content-Type", "application/json")
          .POST(HttpRequest.BodyPublishers.ofByteArray(json.writeValueAsBytes(payload)));
    var response = client.send(b.build(), HttpResponse.BodyHandlers.ofInputStream());
    try (var stream = response.body()) {
      if (response.statusCode() / 100 != 2) throw new IOException();
      byte[] bytes = stream.readNBytes(2000001);
      if (bytes.length > 2000000) throw new IOException();
      return json.readTree(bytes);
    }
  }

  public boolean health() {
    if (url.isBlank() || token.isBlank() || !verified || languages.length != 3) return false;
    try {
      var names = new HashMap<Integer, String>();
      for (var l : call("/languages", null))
        names.put(l.path("id").asInt(), l.path("name").asText());
      String[] prefixes = {"C++", "Java ", "Python 3"};
      for (int i = 0; i < 3; i++)
        if (!names.getOrDefault(languages[i], "").startsWith(prefixes[i])) return false;
      if (!probed) {
        String[] sources = {
          "#include <iostream>\nint main(){std::cout<<3;}",
          "public class Main{public static void main(String[] a){System.out.println(3);}}",
          "print(3)"
        };
        for (int i = 0; i < 3; i++)
          if (run(i, sources[i], "", "3", 2000, 512).status != 0) return false;
        probed = true;
      }
      return true;
    } catch (Exception e) {
      probed = false;
      return false;
    }
  }

  static String normalize(String s) {
    return s.replace("\r\n", "\n").replaceFirst("\\n\\z", "");
  }

  static int verdict(int status, boolean memoryExceeded, String out, String expected) {
    if (memoryExceeded) return 3;
    return switch (status) {
      case 3 -> normalize(out).equals(normalize(expected)) ? 0 : 1;
      case 4 -> 1;
      case 5 -> 2;
      case 6 -> 5;
      case 7, 8, 9, 10, 11, 12, 14 -> 4;
      default -> 8;
    };
  }

  public Result run(int lang, String source, String in, String expected, int ms, int mb)
      throws Exception {
    var body =
        map(
            "source_code",
            b64(source),
            "stdin",
            b64(in),
            "language_id",
            languages[lang],
            "cpu_time_limit",
            ms / 1000.0,
            "wall_time_limit",
            Math.max(8, ms / 250.0),
            "memory_limit",
            mb * 1024,
            "max_processes_and_or_threads",
            64,
            "max_file_size",
            1024,
            "enable_network",
            false);
    String key = call("/submissions?base64_encoded=true&wait=false", body).path("token").asText();
    if (!key.matches("[a-zA-Z0-9_-]{1,128}")) throw new IOException();
    long end = System.nanoTime() + Duration.ofSeconds(65).toNanos();
    while (System.nanoTime() < end) {
      Thread.sleep(350);
      var r = call("/submissions/" + key + "?base64_encoded=true", null);
      int id = r.path("status").path("id").asInt();
      if (id == 1 || id == 2) continue;
      byte[] data = Base64.getMimeDecoder().decode(r.path("stdout").asText(""));
      int v = verdict(id, r.path("memory_exceeded").asBoolean(), new String(data, UTF_8), expected);
      if (v == 8) throw new IOException();
      return new Result(
          data.length > 1048576 ? 4 : v,
          (int) Math.round(r.path("time").asDouble() * 1000),
          r.path("memory").asInt());
    }
    throw new IOException();
  }
}
