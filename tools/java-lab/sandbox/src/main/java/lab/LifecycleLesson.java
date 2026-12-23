package lab;

import com.github.dockerjava.api.DockerClient;
import com.github.dockerjava.api.exception.NotFoundException;
import com.github.dockerjava.api.model.Capability;
import com.github.dockerjava.api.model.HostConfig;

import java.util.List;
import java.util.Map;

/** 第二课：逐步观察同一个容器。只操作本次 create 返回的 ID。 */
public final class LifecycleLesson {
    public static void main(String[] args) throws Exception {
        try (DockerClient docker = LocalDocker.connect()) {
            run(docker);
        }
    }

    static void run(DockerClient docker) {
        // 1. 只构造 Java 对象。此时 Docker 还没有创建容器。
        long bytes = 384L * 1024 * 1024;
        HostConfig limits = HostConfig.newHostConfig()
                .withMemory(bytes)
                .withMemorySwap(bytes)
                .withNanoCPUs(750_000_000L)
                .withPidsLimit(80L)
                .withNetworkMode("none")
                .withReadonlyRootfs(true)
                .withCapDrop(Capability.ALL)
                .withSecurityOpts(List.of("no-new-privileges"));

        // 2. docker create。复用 Box 的 JDK 21 镜像，名称交给 Docker 自动生成。
        var create = docker.createContainerCmd(Box.IMAGE)
                .withHostConfig(limits)
                .withLabels(Map.of("lab", "sift-java-lifecycle"))
                .withUser("65534:65534")
                .withCmd("sleep", "infinity");
        String id = create.exec().getId();

        try {
            // 3. docker inspect。这里读回的是 Docker 保存的配置。
            var info = docker.inspectContainerCmd(id).exec();
            var actual = info.getHostConfig();
            System.out.printf("容器 %.12s  状态=%s%n", id, info.getState().getStatus());
            System.out.printf("内存=%d MiB  内存与交换空间合计=%d MiB  CPU=%.2f  任务上限=%d  网络=%s%n",
                    actual.getMemory() / 1048576, actual.getMemorySwap() / 1048576,
                    actual.getNanoCPUs() / 1_000_000_000.0, actual.getPidsLimit(), actual.getNetworkMode());

            // 4. docker start。启动后重新查询，旧的 info 不会自动刷新。
            docker.startContainerCmd(id).exec();
            var running = docker.inspectContainerCmd(id).exec().getState();
            System.out.printf("状态=%s  宿主机 PID=%d%n", running.getStatus(), running.getPidLong());

            // 5. docker stop -t 2。2 秒是请求停止后的宽限期。
            docker.stopContainerCmd(id).withTimeout(2).exec();
            var stopped = docker.inspectContainerCmd(id).exec().getState();
            System.out.printf("状态=%s  PID=%d%n", stopped.getStatus(), stopped.getPidLong());
        } finally {
            // 6. docker rm -f。即使上面中途抛异常，仍尝试删除本次容器。
            docker.removeContainerCmd(id).withForce(true).exec();
        }

        // 7. 删除后按 ID 查询，预期得到 Docker 的 404。
        try {
            docker.inspectContainerCmd(id).exec();
            throw new IllegalStateException("容器仍存在 " + id);
        } catch (NotFoundException expected) {
            System.out.printf("容器 %.12s 已删除%n", id);
        }
    }
}
