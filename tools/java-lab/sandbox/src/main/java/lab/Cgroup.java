package lab;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;

// 从宿主机读，不在容器里 exec cat。适用于本地 WSL 的 cgroup v2。
record Cgroup(Path dir) {
    static Cgroup of(long pid) throws IOException {
        if (pid <= 0) throw new IOException("容器未运行");
        var line = Files.readAllLines(Path.of("/proc/" + pid + "/cgroup")).stream()
                .filter(s -> s.startsWith("0::/")).findFirst()
                .orElseThrow(() -> new IOException("未找到 cgroup v2"));
        var root = Path.of("/sys/fs/cgroup");
        var dir = root.resolve(line.substring(4)).normalize();
        if (!dir.startsWith(root) || dir.equals(root)) {
            throw new IOException("需要在 Docker 宿主机中运行，无法定位容器控制组");
        }
        return new Cgroup(dir);
    }

    long cpuUs() throws IOException {
        return field("cpu.stat", "usage_usec");
    }

    long oomKills() throws IOException {
        return field("memory.events", "oom_kill");
    }

    long peakBytes() throws IOException {
        return Long.parseLong(Files.readString(dir.resolve("memory.peak")).trim());
    }

    private long field(String file, String key) throws IOException {
        for (String line : Files.readAllLines(dir.resolve(file))) {
            if (line.startsWith(key + " ")) return Long.parseLong(line.substring(key.length() + 1));
        }
        throw new IOException(file + " 缺少指标 " + key);
    }
}
