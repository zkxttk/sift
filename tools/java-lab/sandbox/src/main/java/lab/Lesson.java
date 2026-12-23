package lab;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;

public class Lesson {
    public static void main(String[] args) throws Exception {
        String step = args.length == 0 ? "connect" : args[0];
        try (var docker = LocalDocker.connect()) {
            docker.pingCmd().exec();
            System.out.println("Docker Engine " + docker.versionCmd().exec().getVersion());
            switch (step) {
                case "connect" -> System.out.println("连接成功");
                case "lifecycle" -> LifecycleLesson.run(docker);
                case "box" -> {
                    try (var box = new Box(docker, 256)) {
                        var group = Cgroup.of(box.start());
                        System.out.println(group.dir());
                        System.out.println("CPU (μs) = " + group.cpuUs());
                    }
                }
                case "exec" -> {
                    try (var box = new Box(docker, 256)) {
                        show("JDK", Task.execute(box, 1000, 3000, "java", "-version"));
                    }
                }
                case "check" -> Checks.run(docker);
                case "judge" -> {
                    String source = Files.readString(Path.of("../Main.java"));
                    var result = Sandbox.submit(docker, source, List.of("10 20\n", "-5 8\n"));
                    show("编译", result.compilation());
                    int i = 0;
                    for (Task test : result.tests()) show("测试点 " + ++i, test);
                }
                default -> throw new IllegalArgumentException("使用 connect、lifecycle、box、exec、judge 或 check");
            }
        }
    }

    private static void show(String label, Task result) {
        System.out.printf("%s %s exit=%s CPU=%.2f ms wall=%d ms peak=%.2f MiB%n",
                label, result.status(), result.exitCode(), result.cpuUs() / 1000.0,
                result.wallMs(), result.peakBytes() / 1048576.0);
        System.out.print(result.stdout());
        System.err.print(result.stderr());
    }
}
