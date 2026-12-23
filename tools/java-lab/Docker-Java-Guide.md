# 从控制台到 Java 判题环境：Docker 动手笔记

在 WSL 里运行 `docker run -it … bash`，看起来像打开了另一个控制台。接下来试着把控制台关掉，看看什么时候容器会停，什么时候它还在运行。理解这个区别，就能解释为什么有的容器能跑几天，有的只存在一秒。

**实验环境**　Windows → WSL2 / Ubuntu 22.04 → Docker Engine → Microsoft OpenJDK 21。所有实验只用自己写的可信程序。以下代码块默认在 **WSL 的 Bash 终端**里执行。标有「容器内」的命令在进入 Bash 后输入。代码块里的命令可以复制，不含提示符。

| 想弄清的问题 | 从哪一节开始 |
| --- | --- |
| 下载的镜像和正在运行的容器有什么区别？ | 1、2 |
| 没有 `-t` 能否连续执行命令？ | 3 |
| 退出 Bash 后容器还在吗？文件呢？ | 4、5 |
| 容器和 WSL 共享什么？内存限制如何查看？ | 6 |
| 怎样传入源码和测试数据，编译一次跑多组？ | 7、8 |
| 以后忘记命令、遇到报错怎么办？ | 9、10 |

## 1. 准备实验目录，先跑通一次

打开 Ubuntu 终端，在**同一个终端**中依次操作。换窗口后要重新执行前两行，因为 `IMG` 是当前 Shell 里的变量。

```bash
cd ~/mywork/java-code/sift/tools/java-lab
IMG=mcr.microsoft.com/openjdk/jdk:21-ubuntu
docker version
docker image ls mcr.microsoft.com/openjdk/jdk
ls -l Main.java run.sh
```

- `docker version` 同时出现 `Client` 和 `Server`，说明命令行工具能联系上管理容器的后台服务。
- `IMG` 是为了少打字。`"$IMG"` 会被 WSL 的 Bash 替换为镜像全名。`mcr.microsoft.com` 是镜像仓库地址，`openjdk/jdk` 是仓库中的镜像名，`21-ubuntu` 是标签。
- 当前电脑已经下载了镜像。换机器时，如果没有对应镜像，先运行 `docker pull "$IMG"`。下载镜像不会启动 Java 程序。
- [Main.java](./Main.java) 读取两个整数，[run.sh](./run.sh) 负责创建容器、编译和运行。这里先看结果，第 7 节再拆开命令。若从未运行过脚本，可先用 `cat run.sh` 查看内容。

```bash
cat Main.java
echo "10 20" | bash run.sh
echo "-5 8" | bash run.sh
```

预期依次输出 `30`、`3`。这里有两个 Bash 容易混淆。`bash run.sh` 由 WSL 执行，脚本中的 `docker run` 再让容器里的 `sh` 执行 Java 命令。

## 2. 一个镜像可以创建多少个容器？

先看一次最短的运行过程。

```bash
docker run --rm --network none "$IMG" java -version
docker ps -a --filter "ancestor=$IMG"
docker image ls mcr.microsoft.com/openjdk/jdk
```

第一条命令在容器里执行 `java -version`，输出应包含 `21`。Java 很快就退出了，`--rm` 随后删除这个容器。第二条命令不会列出刚才的容器，第三条仍能看到镜像。其他使用同一镜像的容器可能还在列表中。

### 从左往右读一条命令

```text
docker run  --rm --network none  "$IMG"  java -version
   ↑               ↑               ↑          ↑
创建并启动       Docker 参数        镜像     容器里的程序和参数
```

镜像提供初始文件和默认启动配置。容器是从镜像创建的实例，有自己的运行状态，通常还有一层可以修改的文件。对学过 Java 的人，可以先把镜像和容器类比成类和实例。连续执行两次 `docker run` 会创建两个新实例。

**谁负责什么？**

```text
你在 WSL 终端输入命令
  └─ Bash 处理变量、引号、管道
      └─ docker 客户端把请求交给 Docker 后台服务
          └─ 后台服务根据镜像创建容器
              └─ 在容器环境中运行指定程序，例如 java 或 bash
```

容器可以只运行一个程序。比如上面的 Java 直接启动，全程用不到交互式控制台。MySQL 容器通常持续运行，因为数据库服务持续处理请求。一次性的 Java 程序执行完就退出，容器也随之停止。

## 3. 把 Bash、标准输入和终端分开看

### 实验 A：带 `-it`，手动敲命令

先在 WSL 运行这一行。

```bash
docker run --rm -it --network none "$IMG" bash
```

**容器内**逐行输入。最后一行会回到 WSL。

```bash
tty
echo "$$"
pwd
cd /tmp
pwd
echo "hello" > note.txt
cat note.txt
exit
```

观察 `tty` 的输出，通常类似 `/dev/pts/0`，编号可能不同。`echo "$$"` 显示当前 Bash 的进程号。`cd` 改变了这个 Bash 的工作目录，所以第二次 `pwd` 会显示 `/tmp`。这里 Bash 是容器的主进程，`exit` 令它退出，`--rm` 删除容器。

### 实验 B：只保留 `-i`，连续执行三条命令

在 WSL 单独运行这一行。

```bash
docker run --rm -i --network none "$IMG" bash
```

**容器内**即使看不到提示符，也可以逐行键入以下命令，每行按回车。

```bash
tty
cd /tmp
pwd
exit
```

预期看到 `not a tty` 和 `/tmp`。这说明 Bash 可以从普通输入流继续读取命令。若通过管道输入，等管道里的数据读完、写入方关闭后，Bash 就会读到 EOF。`tty` 检测的是标准输入是否连接了终端。它在这里报告没有终端属于预期结果。

### 实验 C：把刚才敲的命令一次性交给 Bash

回到 WSL，整段复制，包括最后单独占一行的 `END`。

```bash
docker run --rm -i --network none "$IMG" bash <<'END'
echo "第一次看到的 PID 是 $$"
cd /tmp
pwd
echo "第二次看到的 PID 是 $$"
END
```

两次 PID 相同。`<<'END'` 让 WSL 的 Bash 把中间几行原样送进容器，单引号让 `$$` 留给容器内的 Bash 展开。读到输入结尾（EOF）后它会退出，所以这里不用再写 `exit`。

### 实验 D：连 `-i` 也不用

```bash
docker run --rm --network none "$IMG" bash -c 'cd /tmp && pwd && java -version'
```

`-c` 后面的字符串已经包含了要执行的命令。外层单引号确保 `&&` 交给容器里的 Bash 处理。`&&` 表示前一条命令成功后才继续，适合连接编译和运行两个步骤。

| 写法 | 改变了什么 | 适合的场景 |
| --- | --- | --- |
| `-i` | 保持容器标准输入可用 | 把测试数据通过管道交给 Java |
| `-t` | 分配伪终端，影响终端交互、回显和输出格式 | 配合 `-i` 手工操作 |
| `bash` | 启动能读懂 Shell 命令的程序 | 用 `cd`、`ls` 查看环境 |
| `bash -c '…'` | 直接把命令文本作为参数交给 Bash | 一次执行多步固定操作 |

**记忆方法**　能执行多少条命令，取决于程序如何读取和处理输入。换成 `docker run --rm -it "$IMG" jshell`，同一套终端参数会把你带到 Java 交互环境。试着输入 `1 + 2`，用 `/exit` 退出。

> 判题时通常只用 `-i`。伪终端可能合并标准输出和错误输出，还会影响换行。判题服务需要分别收集答案和诊断信息。

## 4. 退出 Shell、停止容器、删除容器

**先预测**　如果容器本来就在后台运行，你再进去开一个 Bash，输入 `exit` 后会发生什么？

### 4.1 创建一个能反复观察的容器

以下第 4、5 节请在同一个 WSL 窗口完成。用变量 `C` 保存新容器的 ID，每条命令都只操作这一个实验容器。请勿在中途重新赋值。

```bash
C=$(docker run -d --init --network none --memory 512m --cpus 1 \
  --pids-limit 64 --tmpfs /tmp:size=32m "$IMG" sleep infinity)
echo "$C"
docker ps --filter "id=$C"
docker top "$C"
```

- `$(…)` 把里面命令的标准输出保存下来。`-d` 让容器在后台运行，Docker 打印新容器的 ID。若没有输出 ID，先检查报错再继续。
- `sleep infinity` 让容器一直有一个运行中的程序。`--init` 在它前面增加一个小型初始化进程，负责转发信号和回收子进程。`docker top` 可以从外面观察这些进程。
- 这次有意省略 `--rm`，方便停止后重新启动。`--tmpfs` 为下一节准备一块临时空间。

### 4.2 在已经运行的容器里启动另一个 Bash

```bash
docker exec -it "$C" bash
```

**容器内**执行以下命令。

```bash
cat /proc/1/comm
echo "$$"
cd /tmp
export COURSE=database
echo "$COURSE"
exit
```

**回到 WSL** 执行以下命令。

```bash
docker ps --filter "id=$C"
docker exec "$C" bash -c 'pwd; echo "COURSE=[$COURSE]"'
```

容器仍在运行。`/proc/1/comm` 显示容器内 PID 1 的进程名，使用 `--init` 时通常能看到 `docker-init`。刚才退出的 Bash 只是 `docker exec` 增加的进程，最初的 `sleep` 仍然在运行。

第二个 Bash 会从容器配置的工作目录开始，输出 `COURSE=[]`。先前的 `cd` 和 `export` 只作用于上一个 Shell 及它启动的子进程。两次 `exec` 虽然使用同一个容器，却各自启动了新的进程。

## 5. 文件到底存在哪里？

### 5.1 同一个容器，两个位置

继续使用上一节的 `C`。这个实验容器允许写入普通目录。

```bash
docker exec "$C" sh -c 'echo saved > /var/tmp/course-note; echo temp > /tmp/course-note'
docker exec "$C" cat /var/tmp/course-note /tmp/course-note
docker diff "$C"
```

第二次 `exec` 可以读到两份文件，输出 `saved` 和 `temp`。`docker diff` 显示容器可写层相对镜像的变化，`A` 表示新增，`C` 表示修改。本机能看到 `A /var/tmp/course-note`，挂载在 tmpfs 里的 `/tmp/course-note` 不在这份清单里。

### 5.2 停止再启动，哪一份还在？

```bash
docker stop "$C"
docker ps -a --filter "id=$C"
docker start "$C"
docker exec "$C" cat /var/tmp/course-note
docker exec "$C" sh -c 'test ! -e /tmp/course-note && echo "tmpfs cleared"'
```

预期能读到 `saved`，然后看到 `tmpfs cleared`。`docker start` 重新运行原容器的启动命令，保留容器可写层。之前挂载到 `/tmp` 的 tmpfs 在容器停止时就已经清空。

**特别留意**　这里的 `/tmp` 会清空，是因为我们显式指定了 `--tmpfs /tmp:…`。仅凭目录名无法判断文件能否保留。

### 5.3 看完再清理

```bash
docker stats --no-stream "$C"
docker inspect --format '{{.HostConfig.Memory}} {{.HostConfig.NanoCpus}} {{.HostConfig.PidsLimit}}' "$C"
docker stop "$C"
docker rm "$C"
unset C
```

`stats` 显示一次实时用量，`inspect` 读取配置。这里应看到 `536870912 1000000000 64`，分别表示 512 MiB、一个 CPU 的配额和 64 个进程或线程的总额度。删除后，`/var/tmp/course-note` 所在的容器可写层也被删除了。镜像不受影响。

如果中途关掉终端，变量 `C` 会丢失。可用 `docker ps -a --filter "ancestor=$IMG"` 找到实验容器，核对 ID 和启动命令后再单独停止、删除它。

| 数据放在哪里 | 停止再启动同一容器 | 删除容器后 | 在课设中的用途 |
| --- | --- | --- | --- |
| 镜像里的 JDK | 保留 | 仍在镜像里 | 复用编译环境 |
| 容器普通可写层 | 保留 | 随容器删除 | 短期实验文件 |
| 显式挂载的 tmpfs | 清空 | 清空 | 保存本次编译产物 |
| 绑定挂载的本机文件 | 保留 | 仍在本机 | 让容器读取 `Main.java` |
| Docker 命名卷 | 保留 | 通常保留，单独管理 | MySQL 持久化数据 |

## 6. 容器与 WSL 共享什么？

先在 WSL 查询，再让容器执行相同的命令。

```bash
uname -r
head -n 2 /etc/os-release
id
hostname
docker run --rm --network none --user 65534:65534 "$IMG" sh -c '
  uname -r
  head -n 2 /etc/os-release
  id
  hostname
  cat /proc/1/comm
  cat /proc/net/dev
'
```

| 观察点 | 怎样理解结果 |
| --- | --- |
| `uname -r` | 显示内核版本。本机 Docker 服务运行在 WSL 里，容器与它使用同一个 Linux 内核 |
| `/etc/os-release` | 显示各自文件系统里的发行版信息。即使内核相同，用户空间的软件版本也可以不同 |
| `id` | 当前进程的用户和组。这里通过数字 ID 指定普通用户，不会自动沿用 WSL 登录用户 |
| `hostname` | 容器通常有自己的主机名，默认常为容器 ID 的前缀 |
| `/proc/1/comm` | 从当前进程视角查看 PID 1，能帮助判断容器的主进程 |
| `/proc/net/dev` | 本次用了 `--network none`，一般只看得到回环设备 `lo` |

本机实测，两边的内核版本都是 `6.6.87.2-microsoft-standard-WSL2`，发行版都是 Ubuntu 22.04.5。WSL 里用户 ID 是 1000，容器里是 65534，容器的网络设备只有 `lo`。以后升级 WSL 或更换镜像，版本号可能变化。

Linux 的 **命名空间（namespace）** 让进程看到各自的进程编号、挂载目录、网络设备等。**控制组（cgroups）** 统计并约束一组进程消耗的资源。**权限和系统调用限制** 决定进程能做哪些操作。它们共同缩小代码的影响范围，容器仍与运行 Docker 的 Linux 主机共享内核。

### 为什么以前用 MySQL 要映射端口？

`-p 127.0.0.1:3307:3306` 将运行 Docker 的主机回环地址上的 3307 端口转发到容器内的 3306。数据库一直监听连接，客户端需要知道从哪里连进来。Java 加法程序通过标准输入读数据、通过标准输出返回结果，全程不需要监听端口。

**没有写 `-p` 只代表没有显式发布这个端口。** 容器默认仍可能向外发起连接。要让练习程序只能使用自己的回环网络，可以显式设置 `--network none`。

## 7. 跟踪一个 Java 文件和一行测试数据

### 7.1 先确认容器能看到什么

```bash
pwd
ls -l Main.java
docker run --rm --network none \
  --mount "type=bind,src=$PWD/Main.java,dst=/Main.java,readonly" \
  "$IMG" sh -c 'ls -l /Main.java; head -n 5 /Main.java'
```

`$PWD` 由外面的 WSL Bash 展开，表示当前实验目录。`src` 指向本机源文件，`dst` 指定容器内的路径。`readonly` 让容器通过这个挂载只能读取源码。等价的简写是 `-v "$PWD/Main.java:/Main.java:ro"`。优先练习 `--mount`，源文件路径拼错时它会直接报错。

只挂载一个文件就够了。整个项目目录可能还包含数据库配置、其他用户的提交和标准答案。即使设为只读，容器里的程序仍然能读到挂载进来的内容。

### 7.2 手动运行一次

```bash
echo "10 20" | docker run --rm -i --network none \
  --mount "type=bind,src=$PWD/Main.java,dst=/Main.java,readonly" \
  "$IMG" sh -c 'javac -d /tmp /Main.java && java -cp /tmp Main'
```

预期输出 `30`。行尾的反斜杠表示下一行仍属于同一条命令，反斜杠后面不要加空格。

```text
文件路径   WSL 的 Main.java ──只读挂载──► /Main.java
                                             │ javac -d /tmp
                                             ▼
                                       /tmp/Main.class
                                             │ java -cp /tmp Main
                                             ▼
数据路径   echo "10 20" ──管道和 -i──► System.in ──加法──► System.out ──► 30
```

- `javac -d /tmp /Main.java` 读取源码，在容器内生成 `/tmp/Main.class`。指定输出目录后，无需在只读源文件旁写入编译结果。
- `java -cp /tmp Main` 在类路径 `/tmp` 下寻找 `Main` 类，然后运行它的 `main` 方法。这里写类名，不加 `.class` 后缀。
- `echo` 将两个整数和换行符交给管道。`Scanner.nextInt()` 消耗输入，`System.out.println` 输出结果。编译失败时 `&&` 会跳过运行步骤。
- `System.in`、`System.out`、`System.err` 分别对应标准输入、标准输出、标准错误。OJ 应当用标准输出对答案，单独处理编译器与运行时错误信息。

### 7.3 回头读项目里的 run.sh

```bash
cat run.sh
echo "7 8" | bash run.sh
echo "$?"
```

预期最后两行是 `15` 和 `0`。`$?` 必须紧接在要检查的命令后读取。这里的 `0` 只说明执行过程成功。假如把加法写成乘法，程序仍可能正常结束，判题服务还得比较输出与标准答案。

| 脚本中的选项 | 在这个实验里做了什么 |
| --- | --- |
| `set -euo pipefail` | 让 Bash 尽早报告命令、未定义变量和管道错误 |
| `cd "$(dirname "$0")"` | 切到脚本所在目录，确保能找到源码 |
| `--read-only` | 根文件系统只读，另外给编译器提供可写的临时目录 |
| `--tmpfs /tmp:rw,nosuid,nodev,size=64m,mode=1777` | 临时空间上限 64 MiB，允许普通用户写入，限制设备文件和特殊权限位的作用 |
| `--user 65534:65534` | 用普通用户和组的数字 ID 运行编译器及程序 |
| `--cap-drop ALL` 与 `--security-opt no-new-privileges` | 移除额外的 Linux 权限，限制通过执行其他程序获得新权限 |
| `--memory 512m` | 约束整个容器的内存，包含 JVM 的堆、线程栈等开销 |
| `--cpus 1` 与 `--pids-limit 64` | 限制 CPU 使用速率及进程和线程总数。死循环仍可能一直运行 |
| `-J-Xmx192m -proc:none` | 限制编译器 JVM 的最大堆，关闭注解处理 |
| `-Xmx128m` | 限制运行用户代码时的 Java 堆。容器内存和 Java 堆是两种不同的统计范围 |

## 8. 进阶练习：只编译一次，运行两组数据

这里专门练习 `docker exec`。只用本目录里的可信加法程序，以下三段在同一个 WSL 窗口按顺序执行。

**第一步，创建后台容器并编译。**

```bash
J=$(docker run -d --rm --init --network none --user 65534:65534 \
  --read-only --tmpfs /tmp:size=64m,mode=1777 \
  --memory 512m --cpus 1 --pids-limit 64 \
  --mount "type=bind,src=$PWD/Main.java,dst=/Main.java,readonly" \
  "$IMG" sleep infinity)
docker exec "$J" javac -proc:none -d /tmp /Main.java
docker exec "$J" ls -l /tmp/Main.class
```

**第二步，分别启动两个 JVM。**

```bash
echo "10 20" | docker exec -i "$J" java -cp /tmp Main
echo "-5 8" | docker exec -i "$J" java -cp /tmp Main
```

两次输出应该是 `30` 和 `3`。每个 JVM 单独读取一组输入，复用之前的 `Main.class`。如果只改了源文件而没有重新编译，运行的仍然是旧字节码。

**第三步，用完立即停止。**

```bash
docker stop "$J"
unset J
```

本次创建时加了 `--rm`，停止后 Docker 会自动删除它。第 5 节的容器则需要手动 `docker rm`。如果编译失败，也记得执行上面的清理步骤。

### 从练习走向 OJ

```text
后端读出一份提交和测试用例
  → 判题服务向容器传入源代码与本次输入
  → 收集退出状态、标准输出、标准错误和资源用量
  → 在容器外比较标准答案
  → 将每个测试点的判定和总成绩写回 MySQL
```

复用容器节省编译时间，但前一个测试点也可能留下文件或后台进程，影响后一个测试点。实际接收不可信代码时，可以编译一次，把编译产物以只读方式交给每个测试点各自的新容器。

**当前脚本仅供学习。** 容器外的判题服务还需分别约束编译和运行时间，限制输出量、控制并发、超时强制终止并回收容器。`--rm` 只在容器退出后生效。不要把 Docker 控制套接字、密钥或数据库目录挂给提交代码。开放给同学使用前，应将判题机与业务服务和数据库隔离。

## 9. 常用命令速查

表中的 `ID` 需要替换为你自己实验容器的 ID 或名称。对已经停止的容器，先启动才能执行 `exec`。

| 想做什么 | 在 WSL 里输入 | 容易忽略的地方 |
| --- | --- | --- |
| 查看镜像 | `docker images` | 与 `docker image ls` 等价 |
| 下载镜像 | `docker pull "$IMG"` | 只下载，不创建容器 |
| 创建新容器 | `docker run --rm "$IMG" java -version` | 程序执行完容器就会退出 |
| 查看运行中的容器 | `docker ps` | 加 `-a` 才包含已停止的容器 |
| 把容器命名为 lab | `docker run -d --init --name lab "$IMG" sleep infinity` | 做完要停止并删除自己创建的 lab |
| 打开新的 Shell | `docker exec -it ID bash` | 退出它通常不影响原主进程 |
| 查看主程序日志 | `docker logs --tail 20 ID` | `exec` 启动的程序输出通常回到执行它的终端 |
| 查看进程和占用 | `docker top ID`、`docker stats --no-stream ID` | 前者看进程，后者看资源 |
| 检查启动配置 | `docker inspect ID` | 输出可能含环境变量，分享前检查敏感信息 |
| 停止或再次启动 | `docker stop ID`、`docker start ID` | 使用 `--rm` 的容器退出后无法再启动 |
| 删除已停止的容器 | `docker rm ID` | 不会删除源镜像 |
| 查看某条命令的参数 | `docker run --help` | 同样可以查 `docker exec --help` |

## 10. 遇到问题时怎么排查？

| 现象 | 优先检查 |
| --- | --- |
| 运行 `bash` 后空白，没有提示符 | 如果只用了 `-i`，试着输入 `pwd` 再按回车。需要完整终端时用 `-it` |
| `the input device is not a TTY` | 输入来自管道时去掉 `-t`，保留 `-i` |
| `invalid reference format` 或镜像名为空 | `echo "$IMG"`，换了终端就重新执行第 1 节的变量赋值 |
| `bind source path does not exist` | 在 WSL 里执行 `pwd` 和 `ls -l Main.java`，检查大小写及路径 |
| `Read-only file system` | 检查 `javac -d /tmp` 和可写的 tmpfs 挂载，无需放开整个根目录 |
| `Could not find or load main class Main` | 先确认编译成功，再检查 `-cp` 指向的目录是否有 `Main.class`，以及两条命令是否用了同一容器 |
| `No such container` | 检查 `docker ps -a`。前一步若用了 `--rm`，结束后容器已经删除 |
| Java 一直等着 | 示例需要两个整数。交互输入时补齐数据并按回车，或用 `echo "1 2"` 配合管道传入 |
| `Cannot connect to the Docker daemon` | 先看 `docker version` 是否有 Server，再检查当前 WSL 发行版里的 Docker 服务和连接上下文 |

### 合上笔记，试着回答

1. 同一镜像连续运行两次 `docker run`，第二次能看到第一次在普通可写层里创建的文件吗？
2. 为什么从 `docker run -it … bash` 退出会停止容器，而从 `docker exec -it … bash` 退出后容器通常仍在运行？
3. 没有 `-t` 时，谁来决定何时停止读取下一条命令？
4. 为什么 Java 代码能读取输入，却不需要发布端口？
5. 只设置 `--cpus 1`，程序运行一秒后会自动停止吗？

<details>
<summary>展开核对答案</summary>

1. 看不到。两次创建的是不同容器。要保留同一个容器的可写层，可以停止后再启动它。
2. 前者的 Bash 是主进程。后者额外启动了一个 Bash，退出后原有主进程还在。
3. 接收输入的程序决定。Bash 可以持续读到 EOF 或执行到 exit，Java 程序可自行决定读取几个数字。
4. Docker 把标准输入传进容器，程序直接读 System.in。发布端口用于网络连接。
5. 不会。CPU 配额限制计算速率。超时需要外部计时和终止机制。

</details>

## 延伸阅读

- [运行容器](https://docs.docker.com/engine/containers/run/)和 [docker run 参数手册](https://docs.docker.com/reference/cli/docker/container/run/)对应第 2、3 节。[docker exec](https://docs.docker.com/reference/cli/docker/container/exec/)说明如何在运行中的容器里再启动进程。
- [绑定挂载](https://docs.docker.com/engine/storage/bind-mounts/)和 [tmpfs](https://docs.docker.com/engine/storage/tmpfs/)介绍第 5、7 节中两种文件来源和保存方式。
- [容器安全机制](https://docs.docker.com/engine/security/)、[资源限制](https://docs.docker.com/engine/containers/resource_constraints/)和 [none 网络驱动](https://docs.docker.com/engine/network/drivers/none/)解释第 6 节观察到的现象，以及第 7 节各项限制的作用。
