package lab;

import com.github.dockerjava.api.DockerClient;
import com.github.dockerjava.api.model.*;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.Map;

// 一个对象只管理自己创建的一个容器。离开 try 作用域时，强制回收它。
final class Box implements AutoCloseable {
    static final String IMAGE = "mcr.microsoft.com/openjdk/jdk:21-ubuntu";
    final DockerClient docker;
    final String id;

    // 对应 docker create。源码文件只读，只有编译时允许写入 classes。
    Box(DockerClient docker, int memoryMiB, Bind... mounts) throws Exception {
        this.docker = docker;
        long bytes = memoryMiB * 1024L * 1024;
        var host = HostConfig.newHostConfig()
                .withNetworkMode("none")
                .withNanoCPUs(1_000_000_000L)
                .withMemory(bytes).withMemorySwap(bytes).withPidsLimit(64L)
                .withReadonlyRootfs(true)
                .withTmpFs(Map.of("/tmp", "rw,nosuid,nodev,size=32m,mode=1777"))
                .withCapDrop(Capability.ALL)
                .withSecurityOpts(List.of("no-new-privileges"))
                .withBinds(mounts);

        var here = Path.of("/proc/self");
        var uid = Files.getAttribute(here, "unix:uid");
        var gid = Files.getAttribute(here, "unix:gid");
        if ("0".equals(uid.toString())) throw new IllegalStateException("请用普通用户运行");
        id = docker.createContainerCmd(IMAGE)
                .withHostConfig(host)
                .withLabels(Map.of("lab", "sift-java-sandbox"))
                .withUser(uid + ":" + gid)
                .withCmd("sleep", "infinity")
                .exec().getId();
    }

    // 对应 docker start 和 docker inspect。返回宿主机 PID。
    long start() {
        docker.startContainerCmd(id).exec();
        var state = docker.inspectContainerCmd(id).exec().getState();
        System.out.printf("容器 %.12s  状态=%s  PID=%d%n", id, state.getStatus(), state.getPidLong());
        return state.getPidLong();
    }

    private boolean removed;
    @Override public void close() {
        if (removed) return;
        docker.removeContainerCmd(id).withForce(true).exec();
        removed = true;
    }
}
