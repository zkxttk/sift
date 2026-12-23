# SIFT 课程设计答辩 03　比赛管理 · Rating 计分 · 消息 · 数据导入导出

10 组功能 · 66 项 Mapper SQL（含公共片段）· 10 个视图 · 9 个存储过程 · 3 个触发器

**复习路线**　从一场比赛的几次提交出发，先算罚时和并列名次，再说明重测后怎样修正 Rating，最后展示消息与文件交换。

可以画出 v_valid → v_first → v_penalty → v_live_rank → v_contest_rank。视图生成实时排名，赛后 register 保留结算结果，student.rating 保存当前积分。

[功能优先级](#priority) · [现场演示](#demo) · [打开同组 SQL](./03-比赛管理、Rating计分、消息与数据导入导出.sql) · [全项目 SQL 明细](../SQL明细.md) · [建表与约束](../01_schema.sql)

## 用一场比赛串起四个模块

假设团队举办一场 10:00 到 11:00 的比赛，最后十分钟封榜。小林在 A 题上先错后对。你要能从比赛配置一直讲到成绩导出，尤其要解释**同一条提交怎样影响榜单，榜单又怎样影响积分**。

### 比赛管理 · 时间到了，数据库要改一次状态吗？

| 对象 | 本场比赛的例子 | 设计原因 |
|---|---|---|
| contest | 赛程、是否公开、封榜 10 分钟 | 保存比赛本身 |
| contest_problem | 比赛 20 的第 1 题对应题库 11 | 同题可在不同比赛使用不同题号和标题 |
| contest_lang | 比赛 20 允许语言 1 | 一场比赛可以允许多种语言 |
| register | 用户 7 报名比赛 20，状态 APPROVED | 主键是用户和比赛，最终成绩也保存在此 |

**要区分两个状态。** `state` 是保存的状态，例如 DRAFT、PUBLISHED、CANCELLED、ARCHIVED。发布后的 `phase` 由视图用当前时间计算，依次可能是待报名、报名中、等待开赛、进行中或已结束。10:05 查询会看到 RUNNING，11:00 查询会看到 ENDED，即使 state 一直是 PUBLISHED。详情看 [ContestServiceImpl](../../backend/src/main/java/cn/sift/service/impl/ContestServiceImpl.java) 和[发布与资格审批](#topic-3)。

**封榜为什么要存快照？** 10:50 进入封榜后，系统首次需要快照时锁定比赛并保存 frozen_board。若 10:55 又有人通过一道题，提交仍然评测，实时榜仍更新，普通用户在封榜期读快照。只把页面上的刷新按钮禁用，无法保证每次查询都返回同一份结果。

### 排名和 Rating · 先算本场成绩，再算跨场积分

**手算一次榜单。** 小林 10:01 答错，10:05 通过，10:06 又通过。下面每一层视图只解决一个问题。

| 视图 | 回答的问题 | 小林的结果 |
|---|---|---|
| v_valid | 是否属于有效比赛提交？ | 假设三次都符合时间、资格和状态条件 |
| v_first | 每题第一次通过是哪次？ | 10:05 |
| v_penalty | 首过前有几次失败？ | 1 次，所以 5 + 20 = 25 分钟 |
| v_live_rank | 每人共解决几题，罚时多少？ | 1 题，25 分钟 |
| v_contest_rank | 与其他选手比较排第几？ | 若另一人也是 1 题但罚时 30 分钟，小林领先 |

**看懂 RANK。** 先比较解决题数，再比较总罚时。两个指标都相同时并列。若两人并列第二，下一人是第四。另一个细节是始终未通过的题没有首次通过记录，因此不会给总罚时再加 20 分钟。见[排名 SQL](#topic-1)。

**分清三个数。** `register.rating_before` 保存该场比赛的赛前积分，`register.rating_deta` 保存该场已应用的增量，`student.rating` 是现在的总积分。假设赛前 1000，本场原来加 50，后来另一场又加 10，当前是 1060。本场重算只应加 30，就把当前积分改为 1060 + 30 − 50 = 1040。若直接算 1000 + 30，就会抹掉另一场的 10 分。

[ScoringService](../../backend/src/main/java/cn/sift/service/impl/ScoringService.java) 决定谁进入计分池，[RatingPolicy](../../backend/src/main/java/cn/sift/RatingPolicy.java) 计算增量，数据库过程锁定记录并应用差额。只有一名合格选手时仍可以有本场名次，但积分变化为 0。见[结算 SQL](#topic-2)。

### 消息管理 · 一场比赛为什么不会每隔 30 秒提醒一次？

[InboxServiceImpl](../../backend/src/main/java/cn/sift/service/impl/InboxServiceImpl.java) 周期性扫描开赛前 30 分钟内的比赛。假设用户 7 已获准报名，首次扫描插入消息。下一次扫描仍符合时间条件，但接收人、消息类型和事件键相同，唯一索引与重复键处理阻止重复插入。

| 字段 | 要回答的问题 |
|---|---|
| reciver | 这条站内信发给谁？字段名沿用项目拼写 |
| kind、event_key | 是什么类型的哪一次事件？ |
| read_at、deleted_at | 是否已读？是否已从收件箱移除？ |

比较三个入口。管理员公告由存储过程批量插入，比赛取消由触发器自动写入，赛前提醒由 Java 定时调用 SQL。消息写入后，页面实时更新由 Java 的 SSE 连接完成。另见[消息 SQL](#topic-6)和[队列开关](#topic-10)。

### 数据导入导出 · 某一道题缺少输出文件会怎样？

假设 ZIP 有两道题，第一题资料完整，第二题缺少 hidden/1.out。[ExchangeServiceImpl](../../backend/src/main/java/cn/sift/service/impl/ExchangeServiceImpl.java) 解析表格和压缩包，校验输入输出配对，再按题目处理事务。第一题可保存，第二题报告错误。整个压缩包损坏则可能在逐行处理之前直接失败。

1. 查标签和重复题，调用第二位同学负责的题目过程，保存私有题、标签、样例和隐藏点。
2. `sp_import_problem` 检查创建者和隐藏点，最后设置是否公开。数据库保存文件路径，Java 读取实际文件并打包导出。
3. 学生表格导入复用第一位同学的账号创建过程。比赛成绩导出由榜单数据和学号、积分变化组成。[导入导出 SQL](#topic-7) 收录了跨模块调用所需的过程。

**自测**　管理员将小林的报名改成 INVALID 后，为什么保留其提交记录仍能从榜单移除他？

<details>
<summary>查看参考回答</summary>

关键是报名条件决定提交是否进入 v_valid，管理员修改资格还会使旧结算失效，后续按差额重新结算。

</details>

<a id="priority"></a>

## 按答辩重要性排序

时间有限时讲前三项。先讲影响数据正确性的规则，再讲查询与维护。每节按业务场景列出可能涉及的语句，分支不必依次执行。跨模块依赖会重复收录。

| 顺序 | 优先级 | 模块 | 功能 | 可能的追问 |
|---|---|---|---|---|
| 01 | 必讲 | 计分与榜单 | [排行榜、首次通过与罚时](#topic-1) | 同一秒内的提交怎么区分先后？ |
| 02 | 必讲 | 计分与榜单 | [Rating 结算与重复结算保护](#topic-2) | 重测后再结算会重复加分吗？ |
| 03 | 必讲 | 比赛与报名 | [比赛发布、报名与资格变更](#topic-3) | 取消资格为什么影响已计算的榜单？ |
| 04 | 重点 | 计分与榜单 | [封榜快照与题目统计](#topic-4) | 为什么一道题的尝试数和提交次数不相等？ |
| 05 | 重点 | 比赛与报名 | [设置计分、提前结束、取消与归档](#topic-5) | 比赛设置计分是否意味着所有人都会加减分？ |
| 06 | 重点 | 消息与监控 | [公告、提醒、通知与已读状态](#topic-6) | 定时任务重复执行为什么不会反复提醒？ |
| 07 | 备查 | 批量导入与导出 | [批量导入题目、学生和导出成绩](#topic-7) | 一条导入失败会影响其他记录吗？ |
| 08 | 备查 | 比赛与报名 | [创建草稿与编排赛题](#topic-8) | 同一道题可以用于不同比赛吗？ |
| 09 | 备查 | 比赛与报名 | [比赛列表、详情与题面](#topic-9) | 为什么不能在视图里直接写当前学生 ID？ |
| 10 | 备查 | 消息与监控 | [评测监控与队列暂停](#topic-10) | 暂停后正在运行的任务会被杀掉吗？ |

<a id="demo"></a>

## 现场演示

在已初始化的 MySQL 8 项目库执行下列只读查询。模拟数据只在单条语句内有效。真实数据查询可能返回空集，演示请使用测试库。


```sql
-- 01 榜单：模拟四名选手，预期名次为 1、2、2、4。用户 ID 只作展示次序。
WITH scores AS (
  SELECT 1 AS uid,5 AS solved,230 AS penalty UNION ALL SELECT 2,4,180
  UNION ALL SELECT 3,4,180 UNION ALL SELECT 4,3,150
)
SELECT uid,solved,penalty,RANK() OVER(ORDER BY solved DESC,penalty) AS position_no
FROM scores ORDER BY solved DESC,penalty,uid;

-- 02 Rating：当前 1050 已经包含原增量 50。新增量 30，只需调整 -20，最终 1030。
WITH adjustment AS (SELECT 1050 AS current_rating,50 AS old_delta,30 AS new_delta)
SELECT current_rating,old_delta,new_delta,GREATEST(0,current_rating+new_delta-old_delta) AS revised_rating
FROM adjustment;

-- 03 比赛：静态状态与动态阶段。只查公开比赛，不展示封榜时的实时个人成绩。
SELECT id,state,phase,isRated,finalVersion FROM v_contest_detail
WHERE visibility='PUBLIC' ORDER BY id DESC LIMIT 8;

-- 04 消息：按类型汇总，已删除记录不参与统计。
SELECT kind,COUNT(*) AS total,SUM(read_at IS NULL) AS unread
FROM message WHERE deleted_at IS NULL GROUP BY kind ORDER BY kind;

-- 05 导出：核对可导出的公开题数量，不展示题面路径和测试点内容。
SELECT difficulty,COUNT(*) AS public_problems FROM v_problem_export
WHERE is_public=1 GROUP BY difficulty ORDER BY difficulty;
```

**源码阅读**　下方可展开查看语句。井号花括号表示 MyBatis 绑定参数，动态标签由框架处理。过程和触发器定义沿用源文件的 $$ 结束符。写操作由应用管理事务，演示时无需安装对象或修改数据。

<a id="topic-1"></a>

## 01　排行榜、首次通过与罚时

**必讲 · ScoringMapper**

先过滤有效赛中提交，找每题首次通过，再统计此前的失败次数。按用户汇总解题数与罚时，最后用 RANK() 分配并列名次。

**同一秒内的提交怎么区分先后？**  先比较 submit_time，时间相同时用提交 ID 打破平局。首次通过后再提交不增加该题罚时。解题数降序、罚时升序，完全相同的成绩并列。

**现场看什么**　开赛后第 1 分钟答错，第 5 分钟通过，第 6 分钟又通过，最终记 1 题、25 分钟罚时。并列名次可为 1、2、2、4。

<details>
<summary>查看业务 SQL · 3 项</summary>

[board](../../backend/src/main/resources/mapper/ScoringMapper.xml#L94) · 查询 · [映射原文](../SQL明细.md#sql-scoring-board)

```sql
-- 查询实时排名与昵称
select v.user_id userId,u.nkname nickname,v.solved,v.penalty,v.position_no as `rank`
from v_contest_rank v join user u on u.id=v.user_id where v.contest_id=#{cid} order by v.solved desc,v.penalty,v.user_id
```

[listCells](../../backend/src/main/resources/mapper/ScoringMapper.xml#L8) · 查询 · [映射原文](../SQL明细.md#sql-scoring-listcells)

```sql
-- 生成选手各题成绩明细
select r.user_id userId,cp.id seq,cp.problem_id problemId,cp.title,
  (select count(*) from v_valid v where v.contest_id=r.contest_id
    and v.user_id=r.user_id
    and v.problem_id=cp.problem_id
    and (f.id is null or (v.submit_time,v.id)<=(f.submit_time,f.id))) attempts,
  f.id is not null passed,timestampdiff(minute,c.contest_begin_time,f.submit_time) firstMinute,
  f.id=(select ff.id from v_first ff where ff.contest_id=c.id
    and ff.problem_id=cp.problem_id
    order by ff.submit_time,ff.id limit 1) firstBlood
  from register r join contest c on c.id=r.contest_id join contest_problem cp on cp.contest_id=r.contest_id
  left join v_first f on f.contest_id=r.contest_id and f.user_id=r.user_id and f.problem_id=cp.problem_id
  where c.id=#{contestId} and r.state='APPROVED' order by r.user_id,cp.id
```

[boardMetadata](../../backend/src/main/resources/mapper/ScoringMapper.xml#L23) · 查询 · [映射原文](../SQL明细.md#sql-scoring-boardmetadata)

```sql
-- 获取榜单版本、截止时间和结算标记
select final_version finalVersion,if(#{frozen},timestampadd(minute,-frozen_time,contest_end_time),now(3)) asOf,finalized_at is null provisional
    from contest
    where id=#{contestId}
```

</details>

<a id="v_valid"></a>

<details>
<summary>视图 · v_valid · 过滤正式比赛的有效提交</summary>

[查看定义文件](../02_views.sql#L4)

```sql
-- 过滤正式比赛的有效提交
CREATE VIEW v_valid AS
 SELECT s.* FROM submit s JOIN `register` r ON r.user_id=s.user_id AND r.contest_id=s.contest_id
 JOIN contest c ON c.id=s.contest_id
 WHERE s.kind='CONTEST' AND s.eligible=1 AND r.state='APPROVED'
 AND c.state IN ('PUBLISHED','ARCHIVED') AND s.submit_time>=c.contest_begin_time
 AND s.submit_time<c.contest_end_time AND s.status BETWEEN 0 AND 5;
```

</details>

<a id="v_first"></a>

<details>
<summary>视图 · v_first · 每题首次通过</summary>

[查看定义文件](../02_views.sql#L11)

```sql
-- 反连接排除同题已有更早通过记录的提交，时间相同则比较 ID。
CREATE VIEW v_first AS
 SELECT a.contest_id,a.user_id,a.problem_id,a.submit_time,a.id
 FROM v_valid a LEFT JOIN v_valid b ON b.contest_id=a.contest_id AND b.user_id=a.user_id
 AND b.problem_id=a.problem_id AND b.status=0 AND (b.submit_time<a.submit_time
 OR (b.submit_time=a.submit_time AND b.id<a.id))
 WHERE a.status=0 AND b.id IS NULL;
```

</details>

<a id="v_penalty"></a>

<details>
<summary>视图 · v_penalty · 计算首次通过之前的罚时</summary>

[查看定义文件](../02_views.sql#L18)

```sql
-- 加罚只数首次通过前的状态 1～5，每次加 20 分钟。
CREATE VIEW v_penalty AS
 SELECT f.contest_id,f.user_id,f.problem_id,
 TIMESTAMPDIFF(MINUTE,c.contest_begin_time,f.submit_time)+20*COUNT(w.id) AS minutes_used
 FROM v_first f JOIN contest c ON c.id=f.contest_id
 LEFT JOIN v_valid w ON w.contest_id=f.contest_id AND w.user_id=f.user_id
 AND w.problem_id=f.problem_id AND w.status BETWEEN 1 AND 5
 AND (w.submit_time<f.submit_time OR (w.submit_time=f.submit_time AND w.id<f.id))
 GROUP BY f.contest_id,f.user_id,f.problem_id,c.contest_begin_time,f.submit_time;
```

</details>

<a id="v_live_rank"></a>

<details>
<summary>视图 · v_live_rank · 每位选手的通过数和总罚时</summary>

[查看定义文件](../02_views.sql#L27)

```sql
-- 每位选手的通过数和总罚时
CREATE VIEW v_live_rank AS
 SELECT r.contest_id,r.user_id,COUNT(p.problem_id) solved,COALESCE(SUM(p.minutes_used),0) penalty
 FROM `register` r LEFT JOIN v_penalty p ON p.contest_id=r.contest_id AND p.user_id=r.user_id
 JOIN contest c ON c.id=r.contest_id
 WHERE r.state='APPROVED' AND c.state IN ('PUBLISHED','ARCHIVED')
 GROUP BY r.contest_id,r.user_id;
```

</details>

<a id="v_contest_rank"></a>

<details>
<summary>视图 · v_contest_rank · 按解题数和罚时计算并列排名</summary>

[查看定义文件](../02_views_extra.sql#L52)

```sql
-- 窗口按比赛分区，排名仅使用解题数和罚时，不能把用户 ID 放进排名条件。
CREATE OR REPLACE VIEW v_contest_rank AS
SELECT v.*, RANK() OVER(PARTITION BY contest_id ORDER BY solved DESC,penalty) position_no FROM v_live_rank v;
```

</details>

<a id="topic-2"></a>

## 02　Rating 结算与重复结算保护

**必讲 · ScoringMapper**

锁定比赛并检查是否满足结算条件。Java 筛选计分选手、计算增量，存储过程按用户 ID 顺序锁定成绩，更新学生积分、报名结果、结算版本和消息。

**重测后再结算会重复加分吗？**  同一版本不能再次提交。重新结算时，当前积分加上新增量再减去旧增量，并保证积分不低于 0。例如 1000 已加 50 成为 1050，新结果为加 30，只需扣回 20，最终为 1030。

**现场看什么**　关注 rating_before、rating_deta 和 final_version。项目字段实际拼写为 rating_deta。参赛个人资料和当前积分不是同一个时间点的快照。

[ScoringService](../../backend/src/main/java/cn/sift/service/impl/ScoringService.java) 根据计分设置、资格、赛前积分、上限和提交情况组建计分池，并列用平均位置。[RatingPolicy](../../backend/src/main/java/cn/sift/RatingPolicy.java) 结合预期与实际排名计算积分变化，再做平均值修正。SQL 负责按版本落库，计分人数少于两人时增量为 0。

<details>
<summary>查看业务 SQL · 6 项</summary>

[captureRatings](../../backend/src/main/resources/mapper/ScoringMapper.xml#L47) · 更新 · [映射原文](../SQL明细.md#sql-scoring-captureratings)

```sql
-- 仅首次结算前补齐赛前积分
update register r join contest c on c.id=r.contest_id
    join student s on s.user_id=r.user_id
    join user u on u.id=s.user_id
    set r.rating_before=s.rating
    where c.state='PUBLISHED'
    and c.contest_begin_time<=now(3)
    and r.state in ('APPROVED','INVALID')
    and u.role=0
    and r.rating_before is null
    and c.final_version=0
```

[pendingContests](../../backend/src/main/resources/mapper/ScoringMapper.xml#L60) · 查询 · [映射原文](../SQL明细.md#sql-scoring-pendingcontests)

```sql
-- 查找待封榜或待结算比赛
select id from contest c where (c.state='PUBLISHED' and now(3)>=timestampadd(minute,-c.frozen_time,c.contest_end_time)
    and now(3)<c.contest_end_time
    and frozen_board is null) or (state in ('PUBLISHED','ARCHIVED')
    and contest_end_time<=now(3)
    and finalized_at is null)
    order by contest_end_time,id
```

[lockSettlement](../../backend/src/main/resources/mapper/ScoringMapper.xml#L68) · 查询 · [映射原文](../SQL明细.md#sql-scoring-locksettlement)

```sql
-- 锁定比赛并检查结算条件
select is_rated,rating_limit,final_version,group_id,finalized_at is null
    and contest_end_time<=now(3)
    and state in ('PUBLISHED','ARCHIVED') ready
    from contest
    where id=#{contestId} for update
```

[countUnfinished](../../backend/src/main/resources/mapper/ScoringMapper.xml#L76) · 查询 · [映射原文](../SQL明细.md#sql-scoring-countunfinished)

```sql
-- 检查是否仍有未完成的有效提交
select count(*) from submit s join register r on s.user_id=r.user_id
    and s.contest_id=r.contest_id
    where s.contest_id=#{contestId}
    and s.kind='CONTEST'
    and s.eligible=1
    and r.state='APPROVED'
    and s.status>=6
```

[listResults](../../backend/src/main/resources/mapper/ScoringMapper.xml#L86) · 查询 · [映射原文](../SQL明细.md#sql-scoring-listresults)

```sql
-- 读取排名、赛前分、旧积分变化和有效提交情况
select r.user_id uid,r.state,r.rating_before rating,r.rating_deta oldDelta,v.solved,v.penalty,
  exists(select 1 from v_valid x where x.contest_id=r.contest_id and x.user_id=r.user_id) submitted,
  rank() over(order by v.solved desc,v.penalty) positionNo
  from register r left join v_live_rank v on v.user_id=r.user_id and v.contest_id=r.contest_id
  where r.contest_id=#{contestId} and r.state in ('APPROVED','INVALID') order by r.user_id
```

[finalizeContest](../../backend/src/main/resources/mapper/ScoringMapper.xml#L103) · 过程调用 · [映射原文](../SQL明细.md#sql-scoring-finalizecontest)

```sql
-- 按新旧积分差额结算并通知
CALL sp_finalize_contest(#{cid}, #{version}, #{results})
```

</details>

<a id="sp_finalize_contest"></a>

<details>
<summary>存储过程 · sp_finalize_contest · 按新旧积分差额结算并通知</summary>

[查看定义文件](../03_procedures.sql#L262)

```sql
-- 先用 final_version 防止重复结算，再按选手处理积分差额。写入和通知共用外层事务。
CREATE PROCEDURE sp_finalize_contest(p_cid INT,p_version INT,p_rows JSON)
BEGIN
  DECLARE current_rating,old_delta,actual_delta INT;
  IF EXISTS(SELECT 1 FROM submit s JOIN register r ON r.user_id=s.user_id AND r.contest_id=s.contest_id
      WHERE s.contest_id=p_cid AND s.kind='CONTEST' AND s.eligible=1 AND r.state='APPROVED' AND s.status>=6) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='仍有未完成的评测';
  END IF;
  UPDATE contest SET final_version=p_version,finalized_at=NOW(3),makeup_open=(group_id IS NOT NULL)
    WHERE id=p_cid AND final_version=p_version-1 AND finalized_at IS NULL
      AND state IN ('PUBLISHED','ARCHIVED') AND contest_end_time<=NOW(3);
  IF ROW_COUNT()<>1 THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='比赛结算版本失效'; END IF;
  BEGIN
    DECLARE done BOOLEAN DEFAULT FALSE;
    DECLARE uid,delta,position_no,solved_num,minutes_used INT;
    DECLARE why VARCHAR(24);
    DECLARE results_cursor CURSOR FOR
      SELECT t.* FROM JSON_TABLE(p_rows,'$[*]' COLUMNS(
        participant INT PATH '$.uid',change_by INT PATH '$.delta' DEFAULT '0' ON EMPTY,
        reason VARCHAR(24) PATH '$.reason',ranking INT PATH '$.positionNo',
        solved INT PATH '$.solved',penalty INT PATH '$.penalty')) t ORDER BY t.participant;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET done=TRUE;
    OPEN results_cursor;
    apply_scores: LOOP
      FETCH results_cursor INTO uid,delta,why,position_no,solved_num,minutes_used;
      IF done THEN LEAVE apply_scores; END IF;
      SELECT COALESCE(rating_deta,0) INTO old_delta FROM register WHERE contest_id=p_cid AND user_id=uid FOR UPDATE;
      IF done THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='报名记录缺失'; END IF;
      SET actual_delta=COALESCE(delta,0);
      IF actual_delta<>old_delta THEN
        SELECT rating INTO current_rating FROM student WHERE user_id=uid FOR UPDATE;
        IF done THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='积分记录缺失'; END IF;
        SET actual_delta=GREATEST(old_delta-current_rating,actual_delta);
        UPDATE student SET rating=current_rating+actual_delta-old_delta WHERE user_id=uid;
      END IF;
      UPDATE register SET rating_deta=actual_delta,rating_reason=why,final_rank=position_no,
        solved=solved_num,penalty=minutes_used WHERE contest_id=p_cid AND user_id=uid;
      INSERT INTO message(reciver,kind,event_key,content,target_id)
        VALUES(uid,'RESULT',CONCAT(p_cid,'-',p_version),CONCAT('比赛 #',p_cid,' 已结算，评分变化 ',actual_delta),p_cid)
        ON DUPLICATE KEY UPDATE id=message.id;
    END LOOP;
    CLOSE results_cursor;
  END;
END$$
```

</details>

<a id="topic-3"></a>

## 03　比赛发布、报名与资格变更

**必讲 · ContestMapper**

发布过程验证草稿归属、报名截止时间、赛题、隐藏测试点与语言。公开赛等符合条件的报名可自动批准，私有赛受团队关系与邀请状态影响。

**取消资格为什么影响已计算的榜单？**  v_valid 要求报名状态为 APPROVED。管理员把报名改为 INVALID 后，有效成绩范围改变，旧结算时间清空，后续重新计算积分。

**现场看什么**　区分数据库存储的 state 和按当前时间推导的 phase。比赛仍是 PUBLISHED 时，页面可以显示 RUNNING。

<details>
<summary>查看业务 SQL · 8 项</summary>

[lockTeam](../../backend/src/main/resources/mapper/ContestMapper.xml#L72) · 查询 · [映射原文](../SQL明细.md#sql-contest-lockteam)

```sql
-- 锁定所属团队
select id from `group` where id=#{groupId} for update
```

[publish](../../backend/src/main/resources/mapper/ContestMapper.xml#L139) · 过程调用 · [映射原文](../SQL明细.md#sql-contest-publish)

```sql
-- 核对题目、语言与报名截止时间后发布
CALL sp_publish_contest(#{cid}, #{actor})
```

[lockMembership](../../backend/src/main/resources/mapper/ContestMapper.xml#L93) · 查询 · [映射原文](../SQL明细.md#sql-contest-lockmembership)

```sql
-- 锁定报名者的有效入队记录
select id from membership where active_user=#{userId} and group_id=#{groupId} for update
```

[saveRegistration](../../backend/src/main/resources/mapper/ContestMapper.xml#L97) · 插入 · [映射原文](../SQL明细.md#sql-contest-saveregistration)

```sql
-- 写入报名或更新原报名状态
insert into register(user_id,contest_id,membership_id,state)
    values(#{userId},#{contestId},#{membershipId},#{state})
    on duplicate key update membership_id=#{membershipId},state=#{state}
```

[invite](../../backend/src/main/resources/mapper/ContestMapper.xml#L111) · 插入 · [映射原文](../SQL明细.md#sql-contest-invite)

```sql
-- 批量邀请团队在队成员
insert into register(user_id,contest_id,membership_id,state) select user_id,#{contestId},id,'INVITED'
    from membership
    where active_user=#{userId}
    and group_id=#{groupId}
    and not exists(select 1
    from register
    where user_id=#{userId}
    and contest_id=#{contestId})
```

[lockRegistration](../../backend/src/main/resources/mapper/ContestMapper.xml#L122) · 查询 · [映射原文](../SQL明细.md#sql-contest-lockregistration)

```sql
-- 锁定一条报名记录
select state from register where contest_id=#{contestId} and user_id=#{userId} for update
```

[reviewRegistration](../../backend/src/main/resources/mapper/ContestMapper.xml#L143) · 过程调用 · [映射原文](../SQL明细.md#sql-contest-reviewregistration)

```sql
-- 审核参赛资格，管理员变更使结算失效
CALL sp_review_registration(#{state}, #{reason}, #{cid}, #{uid}, #{admin})
```

[listRegistrations](../../backend/src/main/resources/mapper/ContestMapper.xml#L103) · 查询 · [映射原文](../SQL明细.md#sql-contest-listregistrations)

```sql
-- 查询报名名单和审核状态
select r.user_id userId,u.nkname nickname,r.state
    from register r
    join user u on r.user_id=u.id
    where r.contest_id=#{contestId}
    order by r.user_id
```

</details>

<a id="sp_publish_contest"></a>

<details>
<summary>存储过程 · sp_publish_contest · 核对题目、语言与报名截止时间后发布</summary>

[查看定义文件](../03_procedures.sql#L126)

```sql
-- 核对题目、语言与报名截止时间后发布
CREATE PROCEDURE sp_publish_contest(p_cid INT,p_actor INT)
BEGIN
  DECLARE available_count INT;
  SELECT COUNT(*) INTO available_count FROM contest_problem cp JOIN problem p ON p.id=cp.problem_id
    WHERE cp.contest_id=p_cid AND p.deleted_at IS NULL AND (p.is_public=1 OR p.creator=p_actor)
      AND EXISTS(SELECT 1 FROM test_case t WHERE t.problem_id=p.id AND t.is_sample=0) FOR UPDATE;
  UPDATE contest SET state='PUBLISHED'
    WHERE id=p_cid AND creator=p_actor AND state='DRAFT' AND deleted_at IS NULL AND NOW(3)<register_end_time
      AND available_count>0 AND available_count=(SELECT COUNT(*) FROM contest_problem WHERE contest_id=p_cid)
      AND EXISTS(SELECT 1 FROM contest_lang WHERE contest_id=p_cid);
  SELECT ROW_COUNT() AS published;
END$$
```

</details>

<a id="sp_review_registration"></a>

<details>
<summary>存储过程 · sp_review_registration · 审核参赛资格，管理员变更使结算失效</summary>

[查看定义文件](../03_procedures.sql#L140)

```sql
-- 审核参赛资格，管理员变更使结算失效
CREATE PROCEDURE sp_review_registration(p_state VARCHAR(16),p_reason VARCHAR(200),p_cid INT,p_uid INT,p_admin BOOLEAN)
BEGIN
  IF p_admin THEN UPDATE contest SET finalized_at=NULL WHERE id=p_cid; END IF;
  UPDATE register SET state=p_state,invalid_reason=IF(p_state='INVALID',p_reason,NULL)
    WHERE contest_id=p_cid AND user_id=p_uid AND
      ((p_admin AND ((state='APPROVED' AND p_state='INVALID') OR (state='INVALID' AND p_state='APPROVED')))
       OR (NOT p_admin AND state='PENDING' AND p_state IN ('APPROVED','REJECTED')));
  SELECT ROW_COUNT() AS reviewed;
END$$
```

</details>

<a id="v_contest_detail"></a>

<details>
<summary>视图 · v_contest_detail · 动态比赛阶段</summary>

[查看定义文件](../02_views_extra.sql#L35)

```sql
-- 动态比赛阶段
CREATE OR REPLACE VIEW v_contest_detail AS
SELECT c.id,c.creator creatorId,c.title,c.group_id groupId,IF(c.is_public,'PUBLIC','PRIVATE') visibility,
 c.frozen_time frozenTime,c.register_begin_time registerBeginTime,c.register_end_time registerEndTime,
 c.contest_begin_time contestBeginTime,c.contest_end_time contestEndTime,c.is_rated isRated,
 c.rating_limit ratingLimit,c.makeup_open makeupOpen,c.state,c.final_version finalVersion,c.finalized_at finalizedAt,
 CASE WHEN c.state<>'PUBLISHED' THEN c.state WHEN NOW(3)<c.register_begin_time THEN 'UPCOMING'
      WHEN NOW(3)<c.register_end_time THEN 'REGISTERING' WHEN NOW(3)<c.contest_begin_time THEN 'WAITING'
      WHEN NOW(3)<c.contest_end_time THEN 'RUNNING' ELSE 'ENDED' END phase
FROM contest c WHERE c.deleted_at IS NULL;
```

</details>

<a id="topic-4"></a>

## 04　封榜快照与题目统计

**重点 · ScoringMapper**

进入封榜时段后锁定比赛并保存 JSON 快照。普通用户看快照，管理员能看实时榜。更新全站题目与赛题统计时采用不同口径。

**为什么一道题的尝试数和提交次数不相等？**  全站 problem 统计提交次数，contest_problem 按参赛者去重。同一人尝试五次，赛题尝试人数只增加一人。

**现场看什么**　比较 v_problem_people 与有效提交统计。封榜控制展示，后台仍会接收评测结果。

<details>
<summary>查看业务 SQL · 5 项</summary>

[lockFreezeState](../../backend/src/main/resources/mapper/ScoringMapper.xml#L29) · 查询 · [映射原文](../SQL明细.md#sql-scoring-lockfreezestate)

```sql
-- 锁定并判断是否需要封榜快照
select (c.state='PUBLISHED' and now(3)>=timestampadd(minute,-c.frozen_time,c.contest_end_time)
    and now(3)<c.contest_end_time)
    and frozen_board is null needed
    from contest c
    where id=#{contestId} for update
```

[saveSnapshot](../../backend/src/main/resources/mapper/ScoringMapper.xml#L36) · 更新 · [映射原文](../SQL明细.md#sql-scoring-savesnapshot)

```sql
-- 写入封榜 JSON
update contest set frozen_board=#{snapshot} where id=#{contestId}
```

[frozenBoard](../../backend/src/main/resources/mapper/ScoringMapper.xml#L40) · 查询 · [映射原文](../SQL明细.md#sql-scoring-frozenboard)

```sql
-- 封榜时读取已有快照
select cast(frozen_board as char) snapshot
    from contest c
    where c.id=#{contestId}
    and c.state='PUBLISHED' and now(3)>=timestampadd(minute,-c.frozen_time,c.contest_end_time)
    and now(3)<c.contest_end_time
```

[problemIds](../../backend/src/main/resources/mapper/ScoringMapper.xml#L4) · 查询 · [映射原文](../SQL明细.md#sql-scoring-problemids)

```sql
-- 查询需要刷新统计的赛题
select problem_id from contest_problem where contest_id=#{contestId} order by problem_id
```

[refreshStats](../../backend/src/main/resources/mapper/ScoringMapper.xml#L99) · 过程调用 · [映射原文](../SQL明细.md#sql-scoring-refreshstats)

```sql
-- 刷新题目次数和比赛尝试人数
CALL sp_refresh_problem_stats(#{pid}, #{cid})
```

</details>

<a id="sp_refresh_problem_stats"></a>

<details>
<summary>存储过程 · sp_refresh_problem_stats · 刷新题目次数和比赛尝试人数</summary>

[查看定义文件](../03_procedures.sql#L175)

```sql
-- problem 计次数，contest_problem 计去重人数，不能简单做两个相同的累加。
CREATE PROCEDURE sp_refresh_problem_stats(p_pid INT,p_cid INT)
BEGIN
  DECLARE locked_id INT;
  DECLARE total,passed_count INT;
  SELECT id INTO locked_id FROM problem WHERE id=p_pid FOR UPDATE;
  IF locked_id IS NULL THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='题目不存在'; END IF;
  SELECT COUNT(*),COALESCE(SUM(status=0),0) INTO total,passed_count
    FROM v_effective_submission WHERE problem_id=p_pid;
  UPDATE problem SET submit_cnt=total,pass_cnt=passed_count WHERE id=p_pid;
  IF p_cid<>0 THEN
    UPDATE contest_problem cp LEFT JOIN v_problem_people v ON cp.contest_id=v.contest_id AND cp.problem_id=v.problem_id
      SET cp.submit_cnt=COALESCE(v.tried,0),cp.pass_cnt=COALESCE(v.passed,0)
      WHERE cp.contest_id=p_cid AND cp.problem_id=p_pid;
  END IF;
END$$
```

</details>

<a id="v_problem_people"></a>

<details>
<summary>视图 · v_problem_people · 按题目去重统计尝试和通过人数</summary>

[查看定义文件](../02_views.sql#L34)

```sql
-- 按题目去重统计尝试和通过人数
CREATE VIEW v_problem_people AS
 SELECT contest_id,problem_id,COUNT(DISTINCT user_id) tried,
 COUNT(DISTINCT IF(status=0,user_id,NULL)) passed FROM v_valid GROUP BY contest_id,problem_id;
```

</details>

<a id="v_effective_submission"></a>

<details>
<summary>视图 · v_effective_submission · 有效练习、比赛和补题提交</summary>

[查看定义文件](../02_views_extra.sql#L14)

```sql
-- 有效练习、比赛和补题提交
CREATE OR REPLACE VIEW v_effective_submission AS
SELECT s.id,s.user_id,s.problem_id,s.contest_id,s.submit_time,s.lang,s.status,s.kind,s.membership_id
FROM submit s WHERE s.eligible=1 AND s.status BETWEEN 0 AND 5
 AND (s.contest_id IS NULL OR EXISTS (
   SELECT 1 FROM register r JOIN contest c ON c.id=r.contest_id
   WHERE r.user_id=s.user_id AND r.contest_id=s.contest_id AND r.state='APPROVED'
     AND c.state IN ('PUBLISHED','ARCHIVED')));
```

</details>

<a id="topic-5"></a>

## 05　设置计分、提前结束、取消与归档

**重点 · ContestMapper**

管理员设置计分开关和上限。提前结束时调整封榜时长。首次切换到 CANCELLED 自动发消息，归档和开放补题各有权限条件。

**比赛设置计分是否意味着所有人都会加减分？**  还要考虑身份、资格、赛前积分上限、有效提交和计分人数。只有一名符合条件的选手时标为 TOO_FEW。

**现场看什么**　updateRating 修改的是比赛配置，真正更新学生 rating 的是结算过程。

<details>
<summary>查看业务 SQL · 6 项</summary>

[updateRating](../../backend/src/main/resources/mapper/ContestMapper.xml#L67) · 更新 · [映射原文](../SQL明细.md#sql-contest-updaterating)

```sql
-- 启用或取消计分，记录管理员与时间
update contest set is_rated=#{rated},rating_limit=#{ratingLimit},rated_by=#{adminId},rated_at=if(#{rated},now(3),null)
    where id=#{contestId}
```

[endEarly](../../backend/src/main/resources/mapper/ContestMapper.xml#L80) · 更新 · [映射原文](../SQL明细.md#sql-contest-endearly)

```sql
-- 提前结束比赛，修正封榜时长
update contest set frozen_time=least(frozen_time,timestampdiff(minute,contest_begin_time,now(3))),contest_end_time=now(3)
    where id=#{contestId}
```

[cancel](../../backend/src/main/resources/mapper/ContestMapper.xml#L76) · 更新 · [映射原文](../SQL明细.md#sql-contest-cancel)

```sql
-- 取消比赛并关闭补题
update contest set state='CANCELLED',makeup_open=0 where id=#{contestId}
```

[archive](../../backend/src/main/resources/mapper/ContestMapper.xml#L85) · 更新 · [映射原文](../SQL明细.md#sql-contest-archive)

```sql
-- 归档比赛
update contest set state='ARCHIVED' where id=#{contestId}
```

[openMakeup](../../backend/src/main/resources/mapper/ContestMapper.xml#L89) · 更新 · [映射原文](../SQL明细.md#sql-contest-openmakeup)

```sql
-- 开放团队补题
update contest set makeup_open=1 where id=#{contestId}
```

[ratingHistory](../../backend/src/main/resources/mapper/ContestMapper.xml#L130) · 查询 · [映射原文](../SQL明细.md#sql-contest-ratinghistory)

```sql
-- 查看个人已结算积分记录
select r.contest_id contestId,c.title,r.rating_before ratingBefore,r.rating_deta ratingDelta,r.rating_reason ratingReason,r.final_rank finalRank,c.final_version finalVersion
    from register r
    join contest c on c.id=r.contest_id
    where r.user_id=#{userId}
    and c.finalized_at is not null
    order by c.contest_end_time desc
```

</details>

<a id="trg_contest_cancel"></a>

<details>
<summary>触发器 · trg_contest_cancel · 比赛取消时发送通知</summary>

[查看定义文件](../04_triggers.sql#L42)

```sql
-- 只在第一次切换到取消状态时通知，消息事件键还能防止同一事件重复插入。
CREATE TRIGGER trg_contest_cancel AFTER UPDATE ON contest FOR EACH ROW
BEGIN
  IF OLD.state<>'CANCELLED' AND NEW.state='CANCELLED' THEN
    INSERT INTO message(reciver,content,kind,event_key,target_id)
      SELECT user_id,'比赛已取消','REGISTRATION',CONCAT('cancel',contest_id),contest_id
      FROM register WHERE contest_id=NEW.id ON DUPLICATE KEY UPDATE id=message.id;
  END IF;
END$$
```

</details>

<a id="topic-6"></a>

## 06　公告、提醒、通知与已读状态

**重点 · InboxMapper**

公告按请求键向用户分发。定时任务可能多次扫描同一场比赛，消息表通过接收人、类型和事件键唯一约束去重。已读时间与逻辑删除时间独立。

**定时任务重复执行为什么不会反复提醒？**  同一接收人、同一类型和同一事件键命中唯一索引，重复分支不再插入新记录。公告重试按事件键统计原有接收人数。

**现场看什么**　数据库列名沿用 reciver。站内信记录由数据库保存，实时推送由 Java 完成。

<details>
<summary>查看业务 SQL · 10 项</summary>

[sendAnnouncement](../../backend/src/main/resources/mapper/InboxMapper.xml#L83) · 过程调用 · [映射原文](../SQL明细.md#sql-inbox-sendannouncement)

```sql
-- 按请求键发布公告并返回接收人数
CALL sp_send_announcement(#{sender}, #{content}, #{event})
```

[insertReminders](../../backend/src/main/resources/mapper/InboxMapper.xml#L40) · 插入 · [映射原文](../SQL明细.md#sql-inbox-insertreminders)

```sql
-- 给已通过报名的用户发送赛前半小时提醒
insert into message(reciver,kind,event_key,content,target_id) select r.user_id,'REMINDER',concat(c.id,'-',c.contest_begin_time),concat('即将开赛 · ',c.title),c.id
    from contest c
    join register r on r.contest_id=c.id
    where r.state='APPROVED'
    and c.state='PUBLISHED'
    and now(3)>=c.contest_begin_time-interval 30 minute
    and now(3)<c.contest_begin_time
    on duplicate key update content=message.content
```

[messageView](../../backend/src/main/resources/mapper/InboxMapper.xml#L4) · 公共片段，拼接后使用 · [映射原文](../SQL明细.md#sql-inbox-messageview)

```sql
-- 公共消息字段
select id,kind,content,target_id targetId,recive_time receivedAt,read_at readAt
    from message
    where reciver=#{userId}
    and deleted_at is null
```

[listMessages](../../backend/src/main/resources/mapper/InboxMapper.xml#L11) · 查询 · [映射原文](../SQL明细.md#sql-inbox-listmessages)

```sql
-- 筛选用户消息
select id,kind,content,target_id targetId,recive_time receivedAt,read_at readAt
    from message
    where reciver=#{userId}
    and deleted_at is nulland (#{kind} is null or kind=#{kind})
    and (#{unread}=0 or read_at is null)
    order by id desc
```

[findMessage](../../backend/src/main/resources/mapper/InboxMapper.xml#L17) · 查询 · [映射原文](../SQL明细.md#sql-inbox-findmessage)

```sql
-- 读取消息详情
select id,kind,content,target_id targetId,recive_time receivedAt,read_at readAt
    from message
    where reciver=#{userId}
    and deleted_at is nulland id=#{messageId}
```

[countUnread](../../backend/src/main/resources/mapper/InboxMapper.xml#L21) · 查询 · [映射原文](../SQL明细.md#sql-inbox-countunread)

```sql
-- 统计未读数
select count(*) from message where reciver=#{userId} and deleted_at is null and read_at is null
```

[markRead](../../backend/src/main/resources/mapper/InboxMapper.xml#L29) · 更新 · [映射原文](../SQL明细.md#sql-inbox-markread)

```sql
-- 标记单条已读
update message set read_at=coalesce(read_at,now(3))
    where reciver=#{userId}
    and id=#{messageId}
    and deleted_at is null
```

[markAllRead](../../backend/src/main/resources/mapper/InboxMapper.xml#L25) · 更新 · [映射原文](../SQL明细.md#sql-inbox-markallread)

```sql
-- 全部标为已读
update message set read_at=now(3) where reciver=#{userId} and read_at is null and deleted_at is null
```

[deleteMessage](../../backend/src/main/resources/mapper/InboxMapper.xml#L36) · 更新 · [映射原文](../SQL明细.md#sql-inbox-deletemessage)

```sql
-- 逻辑删除消息
update message set deleted_at=now(3) where reciver=#{userId} and id=#{messageId} and deleted_at is null
```

[latestMessageId](../../backend/src/main/resources/mapper/InboxMapper.xml#L51) · 查询 · [映射原文](../SQL明细.md#sql-inbox-latestmessageid)

```sql
-- 获取最新消息 ID 用于推送
select coalesce(max(id),0) from message where reciver=#{userId}
```

</details>

<a id="sp_send_announcement"></a>

<details>
<summary>存储过程 · sp_send_announcement · 按请求键发布公告并返回接收人数</summary>

[查看定义文件](../03_procedures.sql#L307)

```sql
-- 按请求键发布公告并返回接收人数
CREATE PROCEDURE sp_send_announcement(p_sender INT,p_content VARCHAR(200),p_event VARCHAR(96))
BEGIN
  IF NOT EXISTS(SELECT 1 FROM user WHERE id=p_sender AND role=2 AND deleted_at IS NULL) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='仅管理员可发布公告';
  END IF;
  INSERT INTO message(reciver,kind,sender,content,event_key)
    SELECT id,'ANNOUNCEMENT',p_sender,p_content,p_event FROM user WHERE deleted_at IS NULL
    ON DUPLICATE KEY UPDATE id=message.id;
  SELECT COUNT(*) AS recipients FROM message WHERE kind='ANNOUNCEMENT' AND event_key=p_event;
END$$
```

</details>

<a id="trg_application_notify"></a>

<details>
<summary>触发器 · trg_application_notify · 入队审核通过或拒绝时发送通知</summary>

[查看定义文件](../04_triggers.sql#L81)

```sql
-- 入队审核通过或拒绝时发送通知
CREATE TRIGGER trg_application_notify AFTER UPDATE ON group_apply FOR EACH ROW
BEGIN
  IF OLD.state='PENDING' AND NEW.state IN ('REJECTED','APPROVED') THEN
    INSERT INTO message(reciver,kind,event_key,content,target_id)
    VALUES(NEW.user_id,'TEAM',CONCAT(IF(NEW.state='APPROVED','approve','reject'),NEW.id),
      IF(NEW.state='APPROVED',CONCAT('已加入团队 #',NEW.group_id),'入队申请未通过'),NEW.group_id)
    ON DUPLICATE KEY UPDATE id=message.id;
  END IF;
END$$
```

</details>

<a id="trg_judge_finish_notify"></a>

<details>
<summary>触发器 · trg_judge_finish_notify · 有效租约内完成评测时发送通知</summary>

[查看定义文件](../04_triggers.sql#L69)

```sql
-- 有效租约内完成评测时发送通知
CREATE TRIGGER trg_judge_finish_notify AFTER UPDATE ON judge_job FOR EACH ROW
BEGIN
  IF OLD.status=7 AND OLD.lease_until>NOW(3) AND NEW.status IN (0,1,2,3,4,5,8) THEN
    INSERT INTO message(reciver,kind,event_key,content,target_id)
      SELECT user_id,'RESULT',CONCAT('job-',NEW.submit_id,'-',NEW.version_no),
             CONCAT('提交 #',NEW.submit_id,' 已评测，状态 ',NEW.status),NEW.submit_id
      FROM submit WHERE id=NEW.submit_id AND version_no=NEW.version_no
      ON DUPLICATE KEY UPDATE id=message.id;
  END IF;
END$$
```

</details>

<a id="topic-7"></a>

## 07　批量导入题目、学生和导出成绩

**备查 · ExchangeMapper**

Java 解析 ZIP 或 Excel 并校验文件。导入题目先保存私有题和测试点，再验证隐藏点并设置公开状态。学生导入复用账号创建过程。

**一条导入失败会影响其他记录吗？**  按记录划分事务，失败的记录回滚并写入错误报告，其他记录可继续。题面、源码和测试内容由文件系统管理。

**现场看什么**　导出题目时隐藏点由 includeCases 控制。成绩导出查询学号和本场积分变化。

<details>
<summary>查看业务 SQL · 7 项</summary>

[findTag](../../backend/src/main/resources/mapper/ExchangeMapper.xml#L4) · 查询 · [映射原文](../SQL明细.md#sql-exchange-findtag)

```sql
-- 按名称查找已有标签
select id from algorithm where title=#{title}
```

[countDuplicateProblems](../../backend/src/main/resources/mapper/ExchangeMapper.xml#L8) · 查询 · [映射原文](../SQL明细.md#sql-exchange-countduplicateproblems)

```sql
-- 检查导入题目重名
select count(*) from problem where creator=#{creatorId} and title=#{title} and deleted_at is null
```

[finishImport](../../backend/src/main/resources/mapper/ExchangeMapper.xml#L36) · 过程调用 · [映射原文](../SQL明细.md#sql-exchange-finishimport)

```sql
-- 检查导入题目的隐藏点并设置可见性
CALL sp_import_problem(#{pid}, #{creator}, #{published})
```

[exportProblem](../../backend/src/main/resources/mapper/ExchangeMapper.xml#L12) · 查询 · [映射原文](../SQL明细.md#sql-exchange-exportproblem)

```sql
-- 获取导出题目资料
select title,desc_path,difficulty,time_ms,memory_mb,is_public
    from v_problem_export
    where id=#{problemId}
    and (is_public=1 or creator=#{userId})
```

[listTags](../../backend/src/main/resources/mapper/ExchangeMapper.xml#L19) · 查询 · [映射原文](../SQL明细.md#sql-exchange-listtags)

```sql
-- 读取题目的标签名称
select a.title from label l join algorithm a on a.id=l.algorithm_id
    where l.problem_id=#{problemId}
    order by a.id
```

[listCases](../../backend/src/main/resources/mapper/ExchangeMapper.xml#L25) · 查询 · [映射原文](../SQL明细.md#sql-exchange-listcases)

```sql
-- 按权限导出样例或全部测试点
select * from test_case where problem_id=#{problemId} and (is_sample=1 or #{includeCases}=1) order by seq
```

[exportRating](../../backend/src/main/resources/mapper/ExchangeMapper.xml#L29) · 查询 · [映射原文](../SQL明细.md#sql-exchange-exportrating)

```sql
-- 导出参赛学生学号及积分变化
select s.stu_id,r.rating_deta from register r
    left join student s on r.user_id=s.user_id
    where r.user_id=#{userId}
    and r.contest_id=#{contestId}
```

</details>

<a id="sp_import_problem"></a>

<details>
<summary>存储过程 · sp_import_problem · 检查导入题目的隐藏点并设置可见性</summary>

[查看定义文件](../03_procedures.sql#L116)

```sql
-- 检查导入题目的隐藏点并设置可见性
CREATE PROCEDURE sp_import_problem(p_id INT,p_creator INT,p_public BOOLEAN)
BEGIN
  IF NOT EXISTS(SELECT 1 FROM problem WHERE id=p_id AND creator=p_creator AND deleted_at IS NULL FOR UPDATE)
    OR NOT EXISTS(SELECT 1 FROM test_case WHERE problem_id=p_id AND is_sample=0) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='导入题目缺少隐藏测试点';
  END IF;
  UPDATE problem SET is_public=p_public WHERE id=p_id;
END$$
```

</details>

<a id="v_problem_export"></a>

<details>
<summary>视图 · v_problem_export · 可导出的题面及标签</summary>

[查看定义文件](../02_views_extra.sql#L67)

```sql
-- 可导出的题面及标签
CREATE OR REPLACE VIEW v_problem_export AS
SELECT id,title,creator,desc_path,difficulty,time_ms,memory_mb,is_public,
 (SELECT JSON_ARRAYAGG(a.title) FROM label l JOIN algorithm a ON a.id=l.algorithm_id
  WHERE l.problem_id=p.id) tag_names
FROM problem p WHERE deleted_at IS NULL;
```

</details>

<a id="sp_save_problem"></a>

<details>
<summary>存储过程 · sp_save_problem · 保存题目及标签</summary>

[查看定义文件](../03_procedures.sql#L85)

```sql
-- 保存题目及标签
CREATE PROCEDURE sp_save_problem(p_id INT,p_creator INT,p_title VARCHAR(20),p_path VARCHAR(100),
 p_public BOOLEAN,p_diff INT,p_ms INT,p_mb INT,p_tags JSON)
BEGIN
  IF p_id IS NULL THEN
    INSERT INTO problem(creator,title,desc_path,is_public,difficulty,time_ms,memory_mb)
      VALUES(p_creator,p_title,p_path,p_public,p_diff,p_ms,p_mb);
    SET p_id=LAST_INSERT_ID();
  ELSE
    IF NOT EXISTS(SELECT 1 FROM problem WHERE id=p_id AND creator=p_creator AND deleted_at IS NULL FOR UPDATE) THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='题目不存在或作者不符';
    END IF;
    UPDATE problem SET title=p_title,desc_path=p_path,is_public=p_public,difficulty=p_diff,time_ms=p_ms,memory_mb=p_mb
      WHERE id=p_id AND creator=p_creator AND deleted_at IS NULL;
    DELETE FROM label WHERE problem_id=p_id;
  END IF;
  INSERT INTO label(problem_id,algorithm_id)
    SELECT p_id,t.tag FROM JSON_TABLE(p_tags,'$[*]' COLUMNS(tag INT PATH '$')) t;
  SELECT p_id AS problemId;
END$$
```

</details>

<a id="sp_replace_cases"></a>

<details>
<summary>存储过程 · sp_replace_cases · 批量替换样例或隐藏测试点</summary>

[查看定义文件](../03_procedures.sql#L106)

```sql
-- 批量替换样例或隐藏测试点
CREATE PROCEDURE sp_replace_cases(p_id INT,p_sample BOOLEAN,p_rows JSON)
BEGIN
  DELETE FROM test_case WHERE problem_id=p_id AND is_sample=p_sample;
  INSERT INTO test_case(problem_id,seq,is_sample,input_path,output_path)
    SELECT p_id,t.seq,p_sample,t.infile_path,t.outfile_path FROM JSON_TABLE(p_rows,'$[*]' COLUMNS(
      seq INT PATH '$.seq',infile_path VARCHAR(100) PATH '$.input',outfile_path VARCHAR(100) PATH '$.output')) t;
END$$
```

</details>

<a id="sp_create_user"></a>

<details>
<summary>存储过程 · sp_create_user · 创建账号及身份记录，冲突返回 0</summary>

[查看定义文件](../03_procedures.sql#L6)

```sql
-- 创建账号及身份记录，冲突返回 0
CREATE PROCEDURE sp_create_user(p_username VARCHAR(32),p_name VARCHAR(10),p_nick VARCHAR(10),
 p_hash VARCHAR(100),p_role INT,p_no VARCHAR(20),p_school VARCHAR(20))
BEGIN
  DECLARE uid INT;
  DECLARE sid VARCHAR(20) DEFAULT IF(p_role=0,p_no,NULL);
  SELECT id INTO uid FROM queue_control WHERE id=1 FOR UPDATE;
  IF p_username=sid OR EXISTS(SELECT 1 FROM user WHERE username IN(p_username,sid) FOR UPDATE)
    OR EXISTS(SELECT 1 FROM student WHERE stu_id IN(p_username,sid) FOR UPDATE) THEN
    SELECT 0 AS created;
  ELSE
    INSERT INTO user(username,name,nkname,pwd,role) VALUES(p_username,p_name,p_nick,p_hash,p_role);
    SET uid=LAST_INSERT_ID();
    CASE p_role
      WHEN 0 THEN INSERT INTO student(user_id,stu_id,school) VALUES(uid,p_no,p_school);
      WHEN 1 THEN INSERT INTO teacher(user_id,teacher_id,school) VALUES(uid,p_no,p_school);
      WHEN 2 THEN INSERT INTO admin(user_id) VALUES(uid);
    END CASE;
    SELECT uid AS created;
  END IF;
END$$
```

</details>

<a id="topic-8"></a>

## 08　创建草稿与编排赛题

**备查 · ContestMapper**

比赛和题目通过 contest_problem 关联，赛内题序与题库 ID 分开。编辑草稿时在事务内替换赛题和语言。

**同一道题可以用于不同比赛吗？**  可以。主键限制同一场比赛不重复选择该题，另一组唯一约束保证场内题号不重复。

**现场看什么**　草稿管理、正式发布和取消属于不同操作。

<details>
<summary>查看业务 SQL · 8 项</summary>

[insertContest](../../backend/src/main/resources/mapper/ContestMapper.xml#L39) · 插入 · [映射原文](../SQL明细.md#sql-contest-insertcontest)

```sql
-- 建立比赛草稿
insert into contest set title=#{title},creator=#{creatorId},desc_path=#{descriptionKey},group_id=#{groupId},is_public=#{published},frozen_time=#{frozenTime},register_begin_time=#{registerBegin},register_end_time=#{registerEnd},contest_begin_time=#{contestBegin},contest_end_time=#{contestEnd}
```

[updateContest](../../backend/src/main/resources/mapper/ContestMapper.xml#L43) · 更新 · [映射原文](../SQL明细.md#sql-contest-updatecontest)

```sql
-- 更新比赛配置
update contest set title=#{title},creator=#{creatorId},desc_path=#{descriptionKey},group_id=#{groupId},is_public=#{published},frozen_time=#{frozenTime},register_begin_time=#{registerBegin},register_end_time=#{registerEnd},contest_begin_time=#{contestBegin},contest_end_time=#{contestEnd}
    where id=#{contestId}
```

[clearEntries](../../backend/src/main/resources/mapper/ContestMapper.xml#L31) · 删除 · [映射原文](../SQL明细.md#sql-contest-clearentries)

```sql
-- 重建赛题前清除旧关联
delete from contest_problem where contest_id=#{contestId}
```

[clearLanguages](../../backend/src/main/resources/mapper/ContestMapper.xml#L35) · 删除 · [映射原文](../SQL明细.md#sql-contest-clearlanguages)

```sql
-- 重建语言配置前清除旧配置
delete from contest_lang where contest_id=#{contestId}
```

[insertLanguage](../../backend/src/main/resources/mapper/ContestMapper.xml#L48) · 插入 · [映射原文](../SQL明细.md#sql-contest-insertlanguage)

```sql
-- 增加允许语言
insert into contest_lang values(#{contestId},#{language})
```

[findAvailableProblem](../../backend/src/main/resources/mapper/ContestMapper.xml#L52) · 查询 · [映射原文](../SQL明细.md#sql-contest-findavailableproblem)

```sql
-- 检查候选赛题
select title from problem where id=#{problemId}
    and deleted_at is null
    and (creator=#{creatorId} or is_public=1)
```

[insertEntry](../../backend/src/main/resources/mapper/ContestMapper.xml#L58) · 插入 · [映射原文](../SQL明细.md#sql-contest-insertentry)

```sql
-- 添加赛题、题号和赛内标题
insert into contest_problem(contest_id,id,problem_id,title)
    values(#{contestId},#{seq},#{problemId},#{title})
```

[deleteDraft](../../backend/src/main/resources/mapper/ContestMapper.xml#L63) · 更新 · [映射原文](../SQL明细.md#sql-contest-deletedraft)

```sql
-- 逻辑删除比赛草稿
update contest set deleted_at=now(3) where id=#{contestId}
```

</details>

<a id="topic-9"></a>

## 09　比赛列表、详情与题面

**备查 · ContestMapper**

视图计算动态阶段，调用方再关联当前用户的报名记录和已批准人数。题面文件通过路径读取。

**为什么不能在视图里直接写当前学生 ID？**  普通视图没有请求参数。当前会话身份由 Java 提供，在外层 SQL 绑定 userId，才能区分每个人的 myState。

**现场看什么**　展示接口按角色检查比赛可见性。

<details>
<summary>查看业务 SQL · 7 项</summary>

[contestView](../../backend/src/main/resources/mapper/ContestMapper.xml#L4) · 公共片段，拼接后使用 · [映射原文](../SQL明细.md#sql-contest-contestview)

```sql
-- 组合比赛信息、当前阶段和本人报名状态
select c.*,(select count(*) from register where contest_id=c.id and state='APPROVED') registered,
    r.state myState,r.rating_reason ratingReason
  from v_contest_detail c left join register r on r.contest_id=c.id and r.user_id=#{userId}
  where 1=1
```

[findContest](../../backend/src/main/resources/mapper/ContestMapper.xml#L11) · 动态 SQL，保留 MyBatis 标签 · [映射原文](../SQL明细.md#sql-contest-findcontest)

```xml
<!-- 查询一场比赛，可加锁 -->
select c.*,(select count(*) from register where contest_id=c.id and state='APPROVED') registered,
    r.state myState,r.rating_reason ratingReason
  from v_contest_detail c left join register r on r.contest_id=c.id and r.user_id=#{userId}
  where 1=1 and c.id=#{contestId}<if test="lock"> FOR UPDATE</if>
```

[listContests](../../backend/src/main/resources/mapper/ContestMapper.xml#L15) · 查询 · [映射原文](../SQL明细.md#sql-contest-listcontests)

```sql
-- 查询未删除比赛及阶段
select c.*,(select count(*) from register where contest_id=c.id and state='APPROVED') registered,
    r.state myState,r.rating_reason ratingReason
  from v_contest_detail c left join register r on r.contest_id=c.id and r.user_id=#{userId}
  where 1=1 order by c.contestBeginTime desc,c.id desc
```

[findDescription](../../backend/src/main/resources/mapper/ContestMapper.xml#L19) · 查询 · [映射原文](../SQL明细.md#sql-contest-finddescription)

```sql
-- 获取比赛描述文件路径
select desc_path from contest where id=#{contestId}
```

[listLanguages](../../backend/src/main/resources/mapper/ContestMapper.xml#L23) · 查询 · [映射原文](../SQL明细.md#sql-contest-listlanguages)

```sql
-- 查看允许使用的语言
select lang from contest_lang where contest_id=#{contestId} order by lang
```

[listEntries](../../backend/src/main/resources/mapper/ContestMapper.xml#L27) · 查询 · [映射原文](../SQL明细.md#sql-contest-listentries)

```sql
-- 按题号读取赛题
select id seq,problem_id problemId,title from contest_problem where contest_id=#{contestId} order by id
```

[problemTitle](../../backend/src/main/resources/mapper/ContestMapper.xml#L126) · 查询 · [映射原文](../SQL明细.md#sql-contest-problemtitle)

```sql
-- 查看比赛内题名
select title from contest_problem where contest_id=#{contestId} and problem_id=#{problemId}
```

</details>

<a id="topic-10"></a>

## 10　评测监控与队列暂停

**备查 · InboxMapper**

队列汇总统计等待与运行任务，监控视图查看节点心跳。管理员更新 queue_control，领取过程读取该行，Java 另外记录审计。

**暂停后正在运行的任务会被杀掉吗？**  暂停只阻止领取新任务，正在运行的任务可以继续完成，用户仍可提交。恢复后继续消费排队任务。

**现场看什么**　未领取的任务尚未分配节点，应单独查询全局队列。

<details>
<summary>查看业务 SQL · 6 项</summary>

[queueSummary](../../backend/src/main/resources/mapper/InboxMapper.xml#L55) · 查询 · [映射原文](../SQL明细.md#sql-inbox-queuesummary)

```sql
-- 汇总排队数、运行数和平均等待时间
select count(if(status=6,1,null)) pending,count(if(status=7,1,null)) running,avg(timestampdiff(microsecond,queued_at,started_at)/1000) averageWaitMs
    from judge_job
```

[countRecentSubmissions](../../backend/src/main/resources/mapper/InboxMapper.xml#L60) · 查询 · [映射原文](../SQL明细.md#sql-inbox-countrecentsubmissions)

```sql
-- 统计最近 5 分钟提交量
select count(*) from submit where submit_time>now(3)-interval 5 minute
```

[listNodes](../../backend/src/main/resources/mapper/InboxMapper.xml#L64) · 查询 · [映射原文](../SQL明细.md#sql-inbox-listnodes)

```sql
-- 查看评测节点和心跳
select node_name nodeName,heartbeat_at heartbeatAt from v_judge_monitor
```

[queuePaused](../../backend/src/main/resources/mapper/InboxMapper.xml#L68) · 查询 · [映射原文](../SQL明细.md#sql-inbox-queuepaused)

```sql
-- 读取队列暂停开关
select paused+0 from queue_control where id=1
```

[recentFailures](../../backend/src/main/resources/mapper/InboxMapper.xml#L72) · 查询 · [映射原文](../SQL明细.md#sql-inbox-recentfailures)

```sql
-- 查询最近 100 条系统错误任务
select submit_id submitId,version_no versionNo,attempt,diagnostic,finished_at finishedAt
    from judge_job
    where status=8
    order by finished_at desc limit 100
```

[updateQueue](../../backend/src/main/resources/mapper/InboxMapper.xml#L79) · 更新 · [映射原文](../SQL明细.md#sql-inbox-updatequeue)

```sql
-- 暂停或恢复任务领取
update queue_control set paused=#{paused} where id=1
```

</details>

<a id="v_judge_monitor"></a>

<details>
<summary>视图 · v_judge_monitor · 节点心跳、运行数与队列状态</summary>

[查看定义文件](../02_views_extra.sql#L60)

```sql
-- 节点心跳、运行数与队列状态
CREATE OR REPLACE VIEW v_judge_monitor AS
SELECT n.id,n.node_name,n.heartbeat_at,IFNULL(n.heartbeat_at>=NOW(3)-INTERVAL 30 SECOND,0) online,
 q.paused,COUNT(IF(j.status=7,1,NULL)) running_count,COUNT(IF(j.status BETWEEN 0 AND 5,1,NULL)) finished_count,
 COUNT(IF(j.status=8,1,NULL)) failed_count
FROM judge_node n JOIN queue_control q ON q.id=1 LEFT JOIN judge_job j ON j.node_id=n.id
GROUP BY n.id,n.node_name,n.heartbeat_at,q.paused;
```

</details>

