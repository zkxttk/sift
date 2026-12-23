# 用 Java 控制 Docker，从一次提交到两个测试点

这个独立的 Maven 练习使用 JDK 21、docker-java 3.7.1、本机 WSL 的 Docker Engine 和 Cgroups v2。只用自己的可信代码做实验。进入 Ubuntu 终端，先切到这里。

```bash
cd ~/mywork/java-code/sift/tools/java-lab/sandbox
```

每个实验都从 [Lesson.main](src/main/java/lab/Lesson.java) 开始。可以先在终端跑一遍，再在 IDE 中以本目录为工作目录、使用 WSL JDK 给 main 传一个参数，按断点跟踪。程序不需要连接数据库。

## 1. 先让 Java 说出 Docker 版本

```bash
mvn -q compile exec:java -Dexec.args=connect
```

打开 [LocalDocker.java](src/main/java/lab/LocalDocker.java)。pom.xml 里的 core 负责构造 Docker 命令，transport-httpclient5 负责发送请求。连接地址是本机的 Unix 套接字 `unix:///var/run/docker.sock`。用普通用户启动，不必打开 TCP 端口。只有管理程序可以访问这个套接字。

```java
try (var docker = LocalDocker.connect()) {
    docker.pingCmd().exec();
    System.out.println(docker.versionCmd().exec().getVersion());
}
```

阅读顺序是从左到右。先有一个客户端，调用 `versionCmd()` 得到一个命令对象，调用 `.exec()` 才发送请求，最后从返回对象中取版本。把最后一行拆成三个变量，分别观察它们的类型。这是本节最重要的练习。

注意同名的两个 exec。SDK 的 `.exec()` 用来提交这一次 API 请求，可以提交查询版本、删除容器等任意操作。终端里的 `docker exec` 特指在运行中的容器里追加一个进程。

## 2. 创建、启动、检查、删除一个容器

```bash
mvn -q compile exec:java -Dexec.args=box
```

依次看 [Box.java](src/main/java/lab/Box.java) 和 [Cgroup.java](src/main/java/lab/Cgroup.java)。在 `Box.start()` 第一行暂停时容器已经创建。在 `inspectContainerCmd` 之后暂停时，sleep 正在运行。打开第二个终端检查。

```bash
docker ps -a --filter label=lab=sift-java-sandbox
```

| 学过的操作 | Java 对应调用 |
| --- | --- |
| docker create | createContainerCmd(IMAGE) 配置完成后调用 exec() |
| --cpus 1 | withNanoCPUs(1_000_000_000L) |
| --memory 256m --memory-swap 256m | withMemory(bytes).withMemorySwap(bytes) |
| -v 宿主机文件:容器文件:ro | new Bind(宿主机路径, new Volume(容器路径), AccessMode.ro) |
| docker start | startContainerCmd(id).exec() |
| docker inspect | inspectContainerCmd(id).exec().getState() |
| docker rm -f | removeContainerCmd(id).withForce(true).exec() |

离开 try 块会调用 Box.close()，正常返回和抛出异常都走这一步。再检查一次列表，应当找不到刚才的 ID。这里读到的 PID 属于 sleep，利用它去读 /proc 下的 cgroup 文件，就能定位整个容器。这里的 CPU 是从容器创建开始的累计值。

## 3. 在正在运行的容器里执行一条命令

```bash
mvn -q compile exec:java -Dexec.args=exec
```

打开 [Task.java](src/main/java/lab/Task.java)。先只看三个调用，暂时跳过资源限制的循环。

1. `execCreateCmd(box.id)` 指定在哪个容器里运行。用 `withCmd("java", "-version")` 这样的参数列表定义要做的事。返回新的 `execId`。
2. `execStartCmd(execId).exec(stream)` 才实际启动程序。Docker 分多次回调 `Output.onNext`，这里按 stdout、stderr 分开保存。Java 的版本信息通常出现在 stderr，正常情况下退出码仍为 0。
3. `inspectExecCmd(execId)` 查询这个程序的退出码。容器内的 sleep 还活着，这时查容器退出码无法说明 Java 的结果。

练习时把 Lesson 里的 `"java", "-version"` 替换为 `"java", "NoSuchClass"`，再看 stderr 和退出码如何变化。做完改回来。

## 4. 编译一次，再运行两次

```bash
mvn -q compile exec:java -Dexec.args=judge
```

在 [Sandbox.submit](src/main/java/lab/Sandbox.java) 循环前打断点。此时编译容器已经删除，临时目录的 classes 下还有 Main.class。每次进入循环都创建新容器。输出中应当看到 3 个不同的容器 ID，两个测试点得到 30 和 3。不要在执行计时循环中长时间暂停，调试时间也会计入墙钟时间。

| 阶段 | 只读挂载 | 可写位置 | 退出后保留什么 |
| --- | --- | --- | --- |
| 编译 | /Main.java | /out 和 /tmp | 宿主机暂存 /out 对应的 classes |
| 单个测试点 | /app 和 /input.txt | 容器专属的 /tmp | Java 保存 Task 对象 |
| 全部完成 | 无 | 无 | 仅返回编译结果和每个测试点的执行结果 |

这版用文件传递标准输入。在本机 SDK 实验中，通过输入流直接传入字节时，等到 EOF 才结束的程序收到了内容却一直等待。现在 Java 每次只挂一个测试点的输入，容器里使用固定的 `exec java -Xmx128m -cp /app Main < /input.txt` 做重定向。没有把用户代码和测试数据拼进命令，也不需要另写 Shell 脚本。

**数据走向**　宿主机的 Java 把输入写到临时文件 → 容器内 System.in 读到文件末尾 → Docker 返回输出帧 → 宿主机的 Java 收集、读取控制组、回收容器。题目的标准答案应当留在沙箱外。这个练习只返回执行结果。EXITED 表示进程结束，exit=0 表示正常退出，两者都不能单独说明答案正确。

**自己改一处**　在 Lesson 的 `List.of("10 20\n", "-5 8\n")` 末尾添加 `"7 8\n"`，运行 judge。先预测会多几个容器，是否需要重新编译每个测试点，再用打印的 ID 和结果验证。接着换成 `"hello\n"`，对比 stdout、stderr 和 exit。

## 5. 验证错误处理

```bash
mvn -q compile exec:java -Dexec.args=check
```

[Checks.java](src/main/java/lab/Checks.java) 使用内置的小程序测试编译错误、临时文件隔离、标准错误、退出码、休眠超时、输出超限和 CPU 超时。它会启动多个一次性容器。也可以在执行后检查是否仍有本练习的容器。

```bash
docker ps -a --filter label=lab=sift-java-sandbox
```

| 数据 | 怎么取得 | 如何理解 |
| --- | --- | --- |
| CPU | cpu.stat 的 usage_usec 前后差 | 包含 JVM 和本次执行期间同组其他进程的消耗 |
| 墙钟时间 | System.nanoTime() 前后差 | 包括 exec 启动、回调和轮询的部分开销，排除了容器创建时间 |
| 内存峰值 | memory.peak | 包含 JVM、文件缓存和 sleep，不能当作 Java 堆峰值 |
| OOM | memory.events 中 oom_kill 计数增长 | 只检测控制组发生的 OOM 终止，JVM 堆错误需要另外分析 |
| 输出 | 按原始字节计数 | stdout 与 stderr 共用 1 MiB 上限，超过时只保留前面的部分 |

默认使用一个 CPU 的配额。编译阶段给 512 MiB、5 秒 CPU 和 15 秒墙钟时间。运行阶段给 256 MiB、1 秒 CPU 和 3 秒墙钟时间，JVM 堆上限 128 MiB。测试点顺序执行，约每 10 ms 轮询一次，可能略有超限。超限时主动停止并清理容器，退出码留空。Docker API 和宿主机访问异常直接抛给调用方处理。

## 使用边界

- 这是单机教学原型。仅运行你自己写的可信代码，不开放给其他用户提交。接入真实服务前，还要隔离判题机、限制并发和宿主机临时目录的磁盘占用、限制输入大小、处理后台服务中断后的残留清理及 SDK 连接阻塞。
- 在 WSL 中运行，要求本地 Docker 套接字可用、有权限读宿主机 /proc 和 Cgroups v2，内核提供 memory.peak。远程 Docker、其他 PID 命名空间或 Windows 本地 JDK 不能直接照用这些路径。
- 镜像使用本机已有的 `mcr.microsoft.com/openjdk/jdk:21-ubuntu`。更换机器后可先执行 `docker pull mcr.microsoft.com/openjdk/jdk:21-ubuntu`。若本机 Maven 网络不稳定，依赖已缓存时可以使用 `mvn -o -q compile exec:java -Dexec.args=judge`。
- 推荐对照 [docker-java 连接示例](https://github.com/docker-java/docker-java/blob/main/docs/getting_started.md)、[Docker Engine 的 Exec 接口](https://docs.docker.com/reference/api/engine/) 和 [Linux Cgroup v2](https://docs.kernel.org/admin-guide/cgroup-v2.html) 阅读。
