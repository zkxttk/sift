# Docker 命令速查表 · Java 算法测评系统

适用于 WSL Ubuntu 的 Bash，配合 [Main.java](./Main.java)、[run.sh](./run.sh) 和 [Docker 实验教程](./Docker-Java-Guide.md) 使用。下文把运行 Docker 的 WSL 称为宿主机。示例用于自己编写的可信代码。

**先记两条路径**

- 手动练习用 `docker run --rm -i`。创建、运行、退出后删除，一条命令完成。
- 想查清每次判题为何结束，用 `docker create → docker start → docker inspect → docker rm`。第 4 节可以直接复制运行。

## 1. 命令、选项和参数放在哪里？

打开新的 WSL 终端，先执行以下两行。`img` 是当前 Bash 的临时变量，大小写敏感，不需要 `export`。

```bash
cd ~/mywork/java-code/sift/tools/java-lab
img=mcr.microsoft.com/openjdk/jdk:21-ubuntu
```

```bash
docker run --rm --network none "$img" java -version
```

| 写法 | 身份 | 谁处理、做什么 |
| --- | --- | --- |
| `docker` | 程序名 | WSL 启动 Docker 客户端 |
| `run` | 子命令 | 创建并启动新容器 |
| `--rm` | 开关选项 | Docker 让容器退出后自动删除，不用再跟值 |
| `--network none` | 选项及其值 | Docker 使用 `none` 网络模式，只保留回环接口 |
| `"$img"` | 位置参数 | Bash 先展开变量，Docker 据此选择镜像 |
| `java` | 容器内的命令 | 本例镜像里要运行的程序 |
| `-version` | Java 的选项 | 交给 Java 处理 |

**位置口诀**　`docker run [Docker 选项] 镜像 [容器内的命令] [程序参数]`。把 `--memory 512m` 放到 `java` 后面，Docker 就不会把它当成容器的内存限制。

## 2. 按判题流程查命令

以下 `ID` 代表容器 ID 或名称，`镜像` 代表镜像名。第 4 节使用 `"$cid"` 自动代入刚创建的容器 ID。

| 阶段 | 常用命令 | 使用时机 |
| --- | --- | --- |
| 环境 | `docker version` | 检查客户端能否连上后台服务 |
| 查镜像 | `docker image ls "$img"` | 确认本地有 JDK 21 |
| 拉镜像 | `docker pull "$img"` | 首次准备环境或主动更新。避免每次提交都下载 |
| 看镜像 | `docker image inspect "$img"` | 查看镜像配置、入口程序等 |
| 新建并运行 | `docker run --rm -i 镜像 命令` | 一次性执行，结束后自动删除 |
| 仅新建 | `docker create -i 镜像 命令` | 先取得 ID，后续可按 ID 监控和清理 |
| 启动 | `docker start -a -i ID` | 启动已创建的容器，连接输出并传入标准输入 |
| 追加进程 | `docker exec -i ID 命令` | 在运行中的容器内再执行一次命令，复用编译结果 |
| 人工调试 | `docker exec -it ID bash` | 进入正在运行且装有 Bash 的容器 |
| 列表 | `docker ps`、`docker ps -a` | 默认只看运行中的容器，加 `-a` 也显示已停止的容器 |
| 看进程 | `docker top ID` | 检查容器里有哪些进程 |
| 看用量 | `docker stats --no-stream ID` | 看运行中的一次资源快照，不能据此推断精确峰值 |
| 看日志 | `docker logs --tail 20 ID` | 日志驱动支持时，查看主程序最后 20 行。`exec` 输出要在调用时收集 |
| 等结束 | `docker wait ID` | 阻塞到容器停止，把容器退出码打印到标准输出。没有判题超时功能 |
| 查结果 | `docker inspect --format '{{.State.ExitCode}}' ID` | 查看容器主进程退出码。先确认进程已结束 |
| 正常停止 | `docker stop -t 2 ID` | 先请求退出，等待 2 秒后仍未退出则强制停止 |
| 强制停止 | `docker kill ID` | 默认立即发送 SIGKILL，供超时处理使用 |
| 清理 | `docker rm ID` | 删除已停止的容器，保留镜像 |
| 兜底清理 | `docker rm -f ID` | 强制删除指定容器，可能丢失退出信息。仅用于已确认属于本次任务的容器 |
| 查帮助 | `docker run --help`、`docker exec --help` | 按子命令查询本机支持的选项 |

**同一个短选项在不同位置可能含义不同。** `docker run -t` 分配伪终端，`docker stop -t 2` 设置停止等待秒数。`docker ps -a` 显示全部容器，`docker start -a` 连接输出。

## 3. 创建容器时的选项

### 3.1 输入输出、身份和工作目录

| 选项示例 | 含义 | 判题怎么选 |
| --- | --- | --- |
| `-i` / `--interactive` | 保持标准输入开启 | 把测试数据传给 `System.in` |
| `-t` / `--tty` | 分配伪终端 | 手动操作才用。自动判题省略，避免合并标准输出和错误输出 |
| `-it` | `-i -t` 的简写 | 适合与 `bash` 一起使用，多次执行命令不依赖 `-t` |
| `-d` / `--detach` | 后台运行并返回容器 ID | 适合 `run` 启动常驻环境。`create` 本身不启动程序 |
| `--rm` | 容器退出后删除 | 临时练习很方便。判题结束后还要检查状态时省略 |
| `--name oj-demo-42` | 起一个唯一容器名 | 方便人工定位。并行任务不要复用同名 |
| `--label lab=oj-java` | 给容器加标签 | 配合 `docker ps -a --filter label=lab=oj-java` 查找 |
| `--pull never` | 只用本地镜像 | 镜像缺失时直接报错，便于区分环境故障 |
| `--init` | 增加小型初始化进程 | 转发信号并回收退出的子进程 |
| `-w /tmp` / `--workdir /tmp` | 指定容器内工作目录 | 影响相对路径，不会把本机文件复制进去 |
| `-e LANG=C.UTF-8` / `--env LANG=C.UTF-8` | 设置容器环境变量 | 只传运行需要的值，排除数据库凭据 |

### 3.2 文件、权限与资源

| 选项示例 | 限制或提供的内容 | 注意事项 |
| --- | --- | --- |
| `--mount "type=bind,src=$PWD/Main.java,dst=/Main.java,readonly"` | 只读挂载一个源文件 | `src` 是宿主机路径，`dst` 是容器内路径 |
| `-v "$PWD/Main.java:/Main.java:ro"` | 上一行的简写，用法二选一 | 路径拼错时 `-v` 可能创建目录，练习推荐 `--mount` |
| `--read-only` | 根文件系统只读 | 可单独为编译产物提供可写临时空间 |
| `--tmpfs /tmp:rw,nosuid,nodev,size=64m,mode=1777` | 给 `/tmp` 最多 64 MiB 临时空间 | 普通用户可写，停止时清空，写入也会消耗内存 |
| `--network none` | 只留容器自己的回环接口 | 加法程序用标准输入，不用 `-p` 发布端口。省略 `-p` 仍可能联网 |
| `-u 65534:65534` / `--user 65534:65534` | 指定用户 ID 和组 ID | 确保这个用户有权读取本次源码 |
| `--cap-drop ALL` | 移除额外的 Linux 权限 | 基础编译和运行一般不需要这些权限 |
| `--security-opt no-new-privileges` | 限制执行新程序时获得额外权限 | 保留 Docker 默认的系统调用限制 |
| `-m 512m` / `--memory 512m` | 容器内存上限为 512 MiB | 全部进程共享，包括 JVM 堆外开销 |
| `--memory-swap 512m` | 内存与交换空间合计上限 | 与 `--memory 512m` 相等时禁止额外交换空间，需要宿主机支持 |
| `--cpus 1` | 限制 CPU 使用速率 | 不绑定某个核心，也不代表运行 1 秒后退出 |
| `--pids-limit 64` | 限制进程和线程的总数 | JVM 自身也需要线程，设得太小会启动失败 |

资源数值是本地加法练习的配置。编译与运行若有不同预算，应分阶段配置。只读挂载仍允许读取文件，因此只挂载当前提交，避免挂载标准答案、项目根目录和 Docker 套接字。

## 4. 可复制的 Java 判题练习

先执行第 1 节开头的两行。以下命令在同一个终端中依次执行，`cid` 只代表这次练习新建的容器。

### A. 只想看看答案

```bash
echo "10 20" | bash run.sh
```

预期输出 `30`。`echo` 和管道 `|` 由 WSL 的 Bash 处理。脚本里的 `docker run --rm -i` 接收输入，执行结束后自动删除容器。

### B. 想看容器为什么结束

**① 创建并保存 ID。** 这次省略 `--rm`，并在原脚本基础上多指定了本地镜像策略、标签和交换空间上限。

```bash
cid=$(docker create -i --pull never --label lab=oj-java \
  --network none --cpus 1 --memory 512m --memory-swap 512m --pids-limit 64 \
  --user 65534:65534 --cap-drop ALL --security-opt no-new-privileges \
  --read-only --tmpfs /tmp:rw,nosuid,nodev,size=64m,mode=1777 \
  --mount "type=bind,src=$PWD/Main.java,dst=/Main.java,readonly" \
  "$img" sh -c 'javac -J-Xmx192m -proc:none -d /tmp /Main.java && java -Xmx128m -cp /tmp Main')
echo "$cid"
```

`$(…)` 把命令的标准输出保存到变量。确认打印出一串容器 ID 再继续。此时还没有开始编译。

**② 启动、输入数据、查看结果。**

```bash
printf '10 20\n' | docker start -a -i "$cid"
rc=$?
echo "CLI 退出码=$rc"
docker inspect --format '状态={{.State.Status}} 退出码={{.State.ExitCode}} OOM={{.State.OOMKilled}}' "$cid"
```

本机用当前加法程序实测得到以下结果。

```text
30
CLI 退出码=0
状态=exited 退出码=0 OOM=false
```

`$?` 读取刚执行完的命令或管道的退出状态，所以要马上保存。`docker inspect` 读取容器状态。若 Docker 连接失败，客户端本身也会报错，不能直接把它归为用户代码错误。

**③ 可选，查看日志和退出码。**

```bash
docker logs --tail 20 "$cid"
docker wait "$cid"
```

本例先看到日志里的 `30`，再看到 `wait` 打印的 `0`。程序已退出，所以 `wait` 立即返回。实际收集答案时选定一个来源，避免把同一份输出读两遍。

**④ 只删除本次容器。**

```bash
docker rm "$cid"
unset cid
```

### 这一行里哪些参数属于 Java？

| 写法 | 谁处理 | 含义 |
| --- | --- | --- |
| `sh -c '…'` | 容器中的 Shell | 按命令字符串执行，外层单引号将内容留给容器解析 |
| `&&` | 容器中的 Shell | 仅当前一步成功才运行下一步 |
| `javac -J-Xmx192m` | 编译器 | 将堆上限参数传给编译器所用的 JVM |
| `-proc:none` | 编译器 | 关闭注解处理 |
| `-d /tmp /Main.java` | 编译器 | 将 `/Main.java` 编译到 `/tmp`，得到 `/tmp/Main.class` |
| `java -Xmx128m` | 运行时 JVM | 设置 Java 堆最大值，容器总内存由 Docker 另行限制 |
| `-cp /tmp Main` | Java 启动器 | 从 `/tmp` 查找并运行 `Main` 类 |

这里的 `javac -d` 指定编译产物目录，`docker run -d` 表示后台运行。先看选项属于哪个命令，再记它的含义。

## 5. 把运行结果转换成 OJ 判定

| 观察到的信号 | 对应的处理 |
| --- | --- |
| 镜像缺失、Docker 服务不可达、挂载失败 | 记录系统错误 `SE`，保留诊断信息 |
| `javac` 返回编译诊断，确认是源码编译失败 | 编译错误 `CE` |
| 判题服务记录超时并主动终止 | 时间超限 `TLE` |
| 输出字节数超过配置上限 | 终止任务并记录输出超限 `OLE` |
| `OOMKilled=true` | 容器发生了内存不足导致的进程终止，结合发生阶段和资源记录判断 `MLE` |
| 运行阶段异常退出，已排除超时、内存限制和系统故障 | 运行错误 `RE` |
| 正常退出 | 按题目规则对比标准输出和标准答案，决定 `AC` 或 `WA` |

**判题时容易误读的信号**

- 退出码 `0` 代表正常结束，仍可能答错。`137` 也不能单独证明超内存，主动强制终止也可能得到它。
- 示例用 `&&` 串起编译和运行，只拿到一个最终退出码。正式判题要分别记录两个阶段的退出状态和错误信息。
- 如果用 `docker exec` 反复运行 Java，应收集每次 `exec` 的退出码和输出。`docker inspect` 里的容器退出码对应主进程，无法代表每次 `exec`。
- `docker stop -t 2` 的 2 秒从请求停止时开始计算。题目限时需要判题服务另行计时，记录触发原因，并按这次任务的容器 ID 终止和回收。只结束本地 Docker 客户端可能留下运行中的容器。
- 接收他人代码前，还要在容器外并发读取并限制标准输出、错误输出和日志大小，做好任务并发控制、异常清理及判题机隔离。不要把用户输入拼成 Shell 命令。

## 官方参考

- [运行容器](https://docs.docker.com/engine/containers/run/)与 [run 参数](https://docs.docker.com/reference/cli/docker/container/run/)涵盖命令格式、选项与退出状态。
- [start](https://docs.docker.com/reference/cli/docker/container/start/)、[exec](https://docs.docker.com/reference/cli/docker/container/exec/) 和 [wait](https://docs.docker.com/reference/cli/docker/container/wait/)分别说明启动容器、新建进程和等待退出。
- [资源限制](https://docs.docker.com/engine/containers/resource_constraints/)、[stats](https://docs.docker.com/reference/cli/docker/container/stats/) 和 [Docker 安全机制](https://docs.docker.com/engine/security/)可用于核对资源和隔离选项。
