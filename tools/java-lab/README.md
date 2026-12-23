# 用 Docker 跑一个 Java 加法程序

以下命令都在 Ubuntu 22.04 的 WSL 终端里运行。练习只用自己编写的可信代码。

## 先动手

1. 进入练习目录，检查 Docker。

   ```bash
   cd ~/mywork/java-code/sift/tools/java-lab
   docker version
   ```

   输出中应同时有 Client 和 Server。

2. 查看镜像里的 Java 版本。当前机器已下载镜像，换机器时可先运行 `docker pull mcr.microsoft.com/openjdk/jdk:21-ubuntu`。

   ```bash
   docker run --rm --network none mcr.microsoft.com/openjdk/jdk:21-ubuntu java -version
   ```

3. 查看源代码和启动脚本，试两组数据。

   ```bash
   cat Main.java
   cat run.sh
   echo "10 20" | bash run.sh
   echo "-5 8" | bash run.sh
   ```

   预期依次输出 30 和 3。也可以单独运行 `bash run.sh`，输入两个整数后按回车。

4. 在编辑器里将 `a + b` 改为 `a * b` 并保存。再次运行 `echo "10 20" | bash run.sh`，预期输出 200。练习完可改回加法。

5. 查看运行后留下的内容。

   ```bash
   ls -l
   docker ps -a --filter ancestor=mcr.microsoft.com/openjdk/jdk:21-ubuntu
   docker image ls mcr.microsoft.com/openjdk/jdk
   ```

   本次运行不会在练习目录生成 Main.class，也不会保留已退出的容器。镜像仍在本机。

## 再理解每一步

- `docker version` 检查命令行客户端和负责管理容器的后台服务是否能通信。
- `docker pull` 下载镜像。镜像包含 Linux 用户空间和 JDK 21，可以反复创建容器。
- `docker run` 创建并启动容器。镜像名后面的命令在容器内执行。运行 `java -version` 查看的是容器内的 Java 版本。
- `echo "10 20" | bash run.sh` 把文本和换行交给脚本。脚本的 `-i` 把标准输入传入容器，Java 的 Scanner 从 System.in 读取两个整数。System.out.println 将结果写回终端。这条路径不需要开放端口。
- 修改源文件后重新运行会得到新结果，因为每次都挂载当前文件并重新编译。无需重新下载或构建 JDK 镜像。
- `docker ps -a` 可以看到仍存在的容器，包括已经停止的容器。`docker image ls` 显示的是可以继续复用的镜像。

## 拆开 run.sh

| 写法 | 作用 |
| --- | --- |
| `set -euo pipefail` | 遇到命令失败、未定义变量或管道错误时停止脚本 |
| `cd "$(dirname "$0")"` | 切换到脚本所在目录，确保 $PWD 指向 Main.java 所在的位置 |
| 行尾的反斜杠 | 把一条长命令拆成多行 |
| `--rm -i` | 容器退出时删除容器，并在运行时保持标准输入可用 |
| `--network none` | 只保留容器自己的回环网络 |
| `--memory 512m --cpus 1 --pids-limit 64` | 限制容器内存、CPU 使用速率以及进程和线程总数 |
| `--user 65534:65534` | 使用普通用户和组的数字 ID 运行 |
| `--cap-drop ALL --security-opt no-new-privileges` | 移除额外的 Linux 权限，禁止通过执行程序获取新权限 |
| `--read-only` | 容器根文件系统设为只读 |
| `--tmpfs /tmp:rw,nosuid,nodev,size=64m,mode=1777` | 给编译器提供可写的临时目录，最多 64 MiB，容器结束后其中的数据消失 |
| `--mount ...` | 只把本机的 Main.java 映射到容器的 /Main.java，容器只读 |
| `sh -c` | 让容器里的 shell 执行后面引号中的命令 |
| `javac -J-Xmx192m -proc:none -d /tmp /Main.java` | 限制编译器 Java 堆大小，关闭注解处理，将编译结果写到 /tmp |
| `&&` | 编译成功后才继续运行 |
| `java -Xmx128m -cp /tmp Main` | 限制运行时 Java 堆大小，从 /tmp 查找 Main.class 并执行 main 方法 |

## 用于课程设计时的边界

每次调用脚本都会编译一次并执行一组输入。它不会自动比较答案、限制运行时间或限制输出量。CPU 额度无法阻止死循环，Java 堆上限也不等于容器总内存上限。接收他人代码前，需在容器外实施超时和输出限制、强制清理，并隔离判题机与数据库。不要将项目根目录、数据库配置、标准答案或 Docker 套接字挂进执行容器。
