package lab;

import com.github.dockerjava.api.DockerClient;
import java.util.List;

final class Checks {
    static void run(DockerClient docker) throws Exception {
        var bad = Sandbox.submit(docker, "public class Main {", List.of("unused"));
        check(bad.compilation().status().equals("EXITED") && bad.compilation().exitCode() != 0
                && !bad.compilation().stderr().isBlank() && bad.tests().isEmpty(), "编译失败后不运行");
        String source = """
                public class Main {
                    public static void main(String[] args) throws Exception {
                        String input = new String(System.in.readAllBytes()).trim();
                        switch (input) {
                            case "write" -> java.nio.file.Files.writeString(java.nio.file.Path.of("/tmp/check"), "test");
                            case "read" -> System.out.println(java.nio.file.Files.exists(java.nio.file.Path.of("/tmp/check")));
                            case "err" -> { System.err.println("诊断"); System.exit(7); }
                            case "cpu" -> {
                                long end = System.nanoTime() + 2_000_000_000L;
                                while (System.nanoTime() < end) Thread.onSpinWait();
                            }
                            case "slow" -> Thread.sleep(6000);
                            case "flood" -> System.out.write(new byte[1100000]);
                        }
                    }
                }
                """;
        var tests = Sandbox.submit(docker, source, List.of("write", "read", "err", "slow", "flood", "cpu")).tests();
        check(tests.size() == 6 && Long.valueOf(0).equals(tests.get(0).exitCode())
                && "false".equals(tests.get(1).stdout().trim()), "测试点文件隔离");
        var err = tests.get(2);
        check(Long.valueOf(7).equals(err.exitCode()) && err.stdout().isEmpty()
                && "诊断".equals(err.stderr().trim()), "标准错误与退出码");
        check(tests.get(3).status().equals("WALL_LIMIT"), "墙钟超时");
        check(tests.get(4).status().equals("OUTPUT_LIMIT")
                && tests.get(4).stdout().length() == 1024 * 1024, "输出上限");
        check(tests.get(5).status().equals("CPU_LIMIT"), "CPU 超时");
    }

    private static void check(boolean condition, String name) {
        if (!condition) throw new AssertionError(name);
        System.out.println("通过 " + name);
    }
}
