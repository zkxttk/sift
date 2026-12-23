# SIFT 算法训练与竞赛评测系统

工作目录为 WSL Ubuntu 22.04 下的 /home/zkx/mywork/java-code/sift。新应用位于 backend 和 frontend。根目录原有 Spring Boot 骨架及 new_table.sql 留作原始资料，启动和建库均不依赖它们。

## 后端分层

业务代码位于 backend/src/main/java/cn/sift，数据库访问统一使用 MyBatis XML。以学生申请入队为例，TeamController.apply 接收请求，TeamServiceImpl.apply 核验身份和成员状态并控制事务，TeamMapper.insertApplication 在同名 XML 中写入申请。

| 目录 | 职责 |
| --- | --- |
| controller | 绑定 HTTP 路由、请求参数、响应状态，调用 Service 接口 |
| dto | 请求参数记录及统计筛选条件 |
| service 和 service/impl | 业务接口、权限、事务、跨模块调用、调度与结算 |
| mapper | 声明 MyBatis 方法，通过 @Param 命名参数 |
| backend/src/main/resources/mapper | 与 Mapper 接口一一对应的 XML 文件，包含查询、写入、行锁和动态条件 |
| common | 会话身份、响应封装、异常、文件存储等共享代码 |

新增数据库操作时，在 Mapper 接口和对应 XML 中增加同名方法与语句。筛选条件使用参数绑定，排序和统计对象使用白名单分支。通用统计使用 v_effective_submission，比赛计分使用 v_valid，封榜条件复用 CommonMapper.xml 中的 freezeWindow。事务由业务层管理，判题节点网络请求在数据库事务外执行。

[数据库操作与功能对照](db/数据库操作与功能对照.md) · [SQL 明细](db/SQL明细.md) · [数据库改造和升级说明](db/数据库改造说明.md)

## 本机运行

在项目根目录执行下列命令。需要 Java 21、MySQL 8 服务端及客户端、Maven、Node 和 npm。首次编译先构建前端，再由 Maven 将前端资源打包进同一个应用。

```bash
bash tools/start.sh
```

浏览器打开 [SIFT](http://127.0.0.1:18081/)。游客能看公开题。首次初始化空开发库时写入 A+B 样题和隐藏点，可以注册学生账号练习。教师由管理员在用户管理页面新建。管理员用户名为 admin。首次启动可通过 SIFT_ADMIN_PASSWORD 传入符合规则的初始密码，否则本机脚本随机生成，只有当前 Linux 用户可读取。

```bash
cat .test-run/mysql/admin.initial
```

请在个人资料里修改密码并移除初始密码文件。已有管理员时启动不会覆盖密码。前台运行时 Ctrl+C 停应用。下列命令分别用于停止独立数据库、重新构建和启动。不要同时运行多个调度实例。

```bash
bash tools/dev-db.sh stop
bash tools/start.sh build
```

本地 MySQL 仅监听 127.0.0.1:33316，库名为 sift-database-gpt，应用用户为 sift。**.test-run/mysql 是持久数据目录**，含数据文件、连接配置、题面及源码。请保护并备份整个目录，不要把它当作构建缓存删除。停止数据库后再进行文件级备份。命令行查看表结构可使用专用实例的管理配置。

```bash
mysql --defaults-file="$PWD/.test-run/mysql/root.cnf" sift-database-gpt -e "SHOW FULL TABLES"
```

## 自行部署

仅对新空库从 db 目录执行 mysql 客户端的 SOURCE init.sql。初始化脚本创建 `sift-database-gpt`，依次安装表、基础视图、扩展视图、存储过程和触发器。旧版库请先备份再按[升级说明](db/数据库改造说明.md)迁移。05_smoke.sql 和 06_workflows.sql 仅用于独立空测试库。Spring 禁用 SQL 自动初始化。

在部署环境配置 DB_URL、DB_USER、DB_PASSWORD 和 SIFT_STORAGE。数据库连接指定 UTC，例如 jdbc:mysql://127.0.0.1:3306/sift-database-gpt?connectionTimeZone=UTC&forceConnectionTimeZoneToSession=true 。应用账号仅需目标库的 SELECT、INSERT、UPDATE、DELETE、EXECUTE。文件目录只供应用用户读写，不能通过静态服务器暴露。管理员初始化仅在首次启动时提供 SIFT_ADMIN_PASSWORD。生产部署用同源 HTTPS，默认安全 Cookie 开启。开发脚本仅用于本机。

```bash
(cd frontend && npm ci && npm run build)
(cd backend && mvn clean package)
java -jar backend/target/sift-server-1.0.jar
```

开发热更新时另开终端执行 cd frontend && npm run dev，Vite 代理 /api 到本机 18081。浏览器使用哈希路由。常用接口前缀 /api/v1，写入前取 /auth/csrf 返回的头名与令牌，登录成功后重新获取。

## 接入隔离判题

仅使用自行管理的独立 Judge0 CE 虚拟机。禁止将地址指向公共服务。虚拟机和判题容器不得挂载宿主目录或接触业务库、管理网、应用凭据。网络与编译选项由节点强制限制，编译限时 15 秒。部署者应在节点侧验证禁网、文件与进程限制、超时、超内存、超输出、编译错误与运行错误，确认无逃逸风险后再允许分发。没有符合条件的节点时，系统保留所有任务并通知管理员。

| 环境变量 | 用途 |
| --- | --- |
| JUDGE_URL | 独立 Judge0 内网地址，不带末尾斜线 |
| JUDGE_TOKEN | 私网服务的 X-Auth-Token，使用环境变量注入 |
| JUDGE_LANGUAGES | 根据节点 /languages 明确配置 C++、Java、Python 3 的 ID，默认 54,62,71 |
| JUDGE_VERIFIED | 默认 false。只在独立节点已完成隔离验收后置 true 并重启 |

应用探测三种语言并运行固定程序，预期输出保留在应用侧。语言编号为 0、1、2。Java 入口是无包名的 Main。仅当节点提供 memory_exceeded 等明确证据时才标为 MLE。原生 Judge0 不提供该扩展时，需在节点侧补充适配。编译诊断只显示简短提示。未联通节点时不得将排队当作评测成功。

## 验证

```bash
bash tools/verify-db.sh
(cd backend && mvn test)
bash tools/test-api.sh
```

接口测试需要已打包的后端、python3、requests，可设置 SIFT_TEST_PYTHON=/usr/bin/python3 指定安装了 requests 的解释器。测试使用临时专用 MySQL 和端口 33319、18089。最后阶段通过本地协议夹具检查队列，不执行用户代码。测试环境和开发实例相互独立。测试范围和待验证项见 PROGRESS.md。需要浏览器流程时可在根目录执行下列命令，浏览器仅对专门创建的本机测试实例操作。

```bash
npm install --prefix .test-run playwright@1.66.1 @sparticuz/chromium@158.0.1
SIFT_BROWSER_TEST=tools/browser.mjs bash tools/test-api.sh
```
