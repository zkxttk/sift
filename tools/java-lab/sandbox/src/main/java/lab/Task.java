package lab;

import com.github.dockerjava.api.async.ResultCallback;
import com.github.dockerjava.api.model.Frame;
import com.github.dockerjava.api.model.StreamType;
import java.io.ByteArrayOutputStream;
import java.time.Duration;
import java.util.concurrent.CompletableFuture;

import static java.nio.charset.StandardCharsets.UTF_8;

// 一次 docker exec 的结果。保留退出码和原始指标，由判题层负责比对答案。
record Task(String status, Long exitCode, String stdout, String stderr,
            long cpuUs, long wallMs, long peakBytes) {
    static Task execute(Box box, long cpuLimitMs, long wallLimitMs,
                        String... argv) throws Exception {
        var docker = box.docker;
        var cg = Cgroup.of(box.start());
        String execId = docker.execCreateCmd(box.id)
                .withAttachStdin(false).withAttachStdout(true).withAttachStderr(true)
                .withTty(false).withCmd(argv).exec().getId();
        var start = docker.execStartCmd(execId);

        try (var stream = new Output()) {
            long oomBefore = cg.oomKills();
            long cpuBefore = cg.cpuUs();
            long begin = System.nanoTime();
            start.exec(stream);

            // 在宿主机轮询。每个 Box 只跑一次任务，触发限制时先保存统计，再立即回收整个容器。
            String state;
            long cpu, wall;
            while (true) {
                boolean finished = stream.done.isDone();
                cpu = cg.cpuUs() - cpuBefore;
                wall = Duration.ofNanos(System.nanoTime() - begin).toMillis();
                if (cg.oomKills() > oomBefore) { state = "OOM"; break; }
                if (stream.tooLarge) { state = "OUTPUT_LIMIT"; break; }
                if (cpu > cpuLimitMs * 1000) { state = "CPU_LIMIT"; break; }
                if (wall > wallLimitMs) { state = "WALL_LIMIT"; break; }
                if (finished) {
                    stream.done.get(); // 抛出 Docker 传输层错误
                    state = "EXITED";
                    break;
                }
                Thread.sleep(10);
            }
            Long exit = null;
            if (state.equals("EXITED")) {
                // exec 的退出码才对应 javac 或 java。容器本身仍在 sleep。
                var info = docker.inspectExecCmd(execId).exec();
                // 输出流关闭与 Docker 更新进程状态可能相差几毫秒。
                for (int retry = 0; retry < 20 && (info.isRunning() || info.getExitCodeLong() == null); retry++) {
                    Thread.sleep(10);
                    info = docker.inspectExecCmd(execId).exec();
                }
                if (info.isRunning() || info.getExitCodeLong() == null)
                    throw new IllegalStateException("exec 尚未结束，不能判定退出状态");
                exit = info.getExitCodeLong();
            }
            long peak = cg.peakBytes();
            if (exit == null) box.close(); // 先终止容器，再关闭输出流，否则可能继续等待用户程序。
            return new Task(state, exit, stream.out.toString(UTF_8), stream.err.toString(UTF_8),
                    cpu, wall, peak);
        }
    }

    // Docker 异步返回多帧，先按字节收集，避免中文跨帧被解码成乱码。
    private static final class Output extends ResultCallback.Adapter<Frame> {
        final CompletableFuture<Void> done = new CompletableFuture<>();
        final ByteArrayOutputStream out = new ByteArrayOutputStream();
        final ByteArrayOutputStream err = new ByteArrayOutputStream();
        volatile boolean tooLarge;

        @Override public void onNext(Frame frame) {
            byte[] bytes = frame.getPayload();
            int remaining = 1024 * 1024 - out.size() - err.size();
            var target = frame.getStreamType() == StreamType.STDERR ? err : out;
            target.write(bytes, 0, Math.min(remaining, bytes.length));
            if (bytes.length > remaining) tooLarge = true;
        }

        @Override public void onComplete() { done.complete(null); }
        @Override public void onError(Throwable error) { done.completeExceptionally(error); }
    }
}
