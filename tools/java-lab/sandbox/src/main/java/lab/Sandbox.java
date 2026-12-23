package lab;

import com.github.dockerjava.api.DockerClient;
import com.github.dockerjava.api.model.AccessMode;
import com.github.dockerjava.api.model.Bind;
import com.github.dockerjava.api.model.Volume;
import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Comparator;
import java.util.ArrayList;
import java.util.List;

// 一次提交一个独立目录。每个执行容器都只能读编译产物。
final class Sandbox {
    record Submission(Task compilation, List<Task> tests) {}

    static Submission submit(DockerClient docker, String source, List<String> inputs) throws Exception {
        Path job = Files.createTempDirectory("sift-judge-");
        try {
            Path src = Files.writeString(job.resolve("Main.java"), source);
            Path classes = Files.createDirectory(job.resolve("classes"));
            Task compilation;
            try (var compiler = new Box(docker, 512,
                    new Bind(src.toString(), new Volume("/Main.java"), AccessMode.ro),
                    new Bind(classes.toString(), new Volume("/out"), AccessMode.rw))) {
                compilation = Task.execute(compiler, 5000, 15000,
                        "javac", "-J-Xmx192m", "-proc:none", "-encoding", "UTF-8",
                        "-d", "/out", "/Main.java");
            }
            if (!Long.valueOf(0).equals(compilation.exitCode()))
                return new Submission(compilation, List.of());

            var results = new ArrayList<Task>();
            for (String input : inputs) {
                Path data = Files.writeString(job.resolve("input-" + results.size()), input);
                try (var runner = new Box(docker, 256,
                        new Bind(data.toString(), new Volume("/input.txt"), AccessMode.ro),
                        new Bind(classes.toString(), new Volume("/app"), AccessMode.ro))) {
                    results.add(Task.execute(runner, 1000, 3000,
                            // 固定的输入重定向，让读到 EOF 的程序也能正常结束。不要拼接提交内容。
                            "sh", "-c", "exec java -Xmx128m -cp /app Main < /input.txt"));
                }
            }
            return new Submission(compilation, List.copyOf(results));
        } finally {
            // 只处理本次创建的临时目录，Files.walk 默认不跟随符号链接。
            cleanup(job);
        }
    }

    private static void cleanup(Path job) throws IOException {
        try (var paths = Files.walk(job)) {
            for (var path : paths.sorted(Comparator.reverseOrder()).toList()) Files.delete(path);
        }
    }
}
