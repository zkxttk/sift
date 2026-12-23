-- SIFT 课程设计答辩 题目管理 · 提交管理 · 数据统计 · 公共模块
-- 10 组功能 · 51 项 Mapper SQL（含公共片段）· 7 个视图 · 6 个存储过程 · 3 个触发器
-- 选择已初始化的 MySQL 8 测试库后执行。只有第一部分的 SELECT 和 WITH 查询会执行。
-- 第二部分为按优先级编排的源码，逐行注释，包含参数、动态标签与数据库对象定义。

-- 01 提交：只检查待评测或运行中的提交。当前版本找不到任务的数量应为 0。
SELECT COUNT(*) AS missing_jobs
FROM submit s LEFT JOIN judge_job j ON j.submit_id=s.id AND j.version_no=s.version_no
WHERE s.status IN (6,7) AND j.submit_id IS NULL;

-- 02 重测：历史任务可有多行，详情只看当前版本。
SELECT d.id,d.versionNo,d.status,d.timeMs,d.memoryKb,COUNT(j.version_no) AS versions
FROM v_submission_detail d LEFT JOIN judge_job j ON j.submit_id=d.id
GROUP BY d.id,d.versionNo,d.status,d.timeMs,d.memoryKb
ORDER BY d.id DESC LIMIT 8;

-- 03 统计：同一题通过三次，另一题失败一次。预期 4 次提交、3 次通过、1 道解题、75%。
WITH attempts AS (
  SELECT 11 AS problem_id,0 AS status UNION ALL SELECT 11,0
  UNION ALL SELECT 11,0 UNION ALL SELECT 12,1
)
SELECT COUNT(*) AS submissions,SUM(status=0) AS accepted,
       COUNT(DISTINCT IF(status=0,problem_id,NULL)) AS solved,
       ROUND(100*SUM(status=0)/NULLIF(COUNT(*),0),2) AS pass_percent
FROM attempts;

-- 04 题库：演示只查询公开且未删除的题目，不读取隐藏测试文件。
SELECT id,difficulty,tags,submit_cnt,ROUND(100*pass_rate,2) AS pass_percent
FROM v_problem_detail WHERE is_public=1 AND deleted_at IS NULL ORDER BY id LIMIT 8;

-- 05 公共条件：统计有效提交，不包含等待或运行状态。
SELECT kind,COUNT(*) AS submissions,SUM(status=0) AS accepted
FROM v_effective_submission GROUP BY kind ORDER BY kind;

-- 第二部分　业务 SQL 及数据库对象源码

-- ===== 01 必讲 | 代码提交、请求去重与自动入队 =====
-- 同一用户先加锁，按 request_id 查重并核对代码及题目等请求内容。新请求保存源码，调用过程校验频率和参赛条件。写入状态 6 的 submit 后，触发器创建同版本 judge_job。
-- 网络重试会不会排两次队？ Java 先检查请求是否等价，数据库再用 UNIQUE(user_id,request_id) 兜底。相同请求返回原记录，新提交才受 5 秒间隔限制。首次插入已完成状态的历史记录不会入队。

-- SubmissionMapper.lockUser · 查询
-- -- 提交前锁定用户并检查状态
-- select status from user where id=#{userId} and status<>2 and deleted_at is null for update

-- SubmissionMapper.findDuplicate · 查询
-- -- 按用户和请求 ID 检查重复提交
-- select * from submit where user_id=#{userId} and request_id=#{requestId}

-- SubmissionMapper.lockMembership · 查询
-- -- 锁定当前入队记录
-- select id from membership where active_user=#{userId} for update

-- SubmissionMapper.lockProblem · 查询
-- -- 锁定待提交题目
-- select id from problem where id=#{problemId} for update

-- SubmissionMapper.submitCode · 过程调用
-- -- 检查提交间隔、语言、报名、补题资格和比赛时间并写入提交
-- CALL sp_submit_code(#{uid}, #{pid}, #{cid}, #{sourceKey}, #{lang}, #{kind}, #{mid}, #{requestId}, #{eligible})

-- 存储过程 · sp_submit_code
-- -- 返回 -1 表示触发频率限制，0 表示条件不满足，正数是新提交 ID。
-- CREATE PROCEDURE sp_submit_code(p_uid INT,p_pid INT,p_cid INT,p_source VARCHAR(100),p_lang INT,
--  p_kind VARCHAR(12),p_mid INT,p_request CHAR(36),p_eligible BOOLEAN)
-- BEGIN
--   -- The caller holds the user lock and compares source content for request replays.
--   IF EXISTS(SELECT 1 FROM submit WHERE user_id=p_uid AND submit_time>NOW(3)-INTERVAL 5 SECOND) THEN
--     SELECT -1 AS created;
--   ELSEIF p_cid IS NOT NULL AND (
--     NOT EXISTS(SELECT 1 FROM contest_lang WHERE contest_id=p_cid AND lang=p_lang)
--     OR NOT EXISTS(SELECT 1 FROM register WHERE contest_id=p_cid AND user_id=p_uid AND state='APPROVED')) THEN
--     SELECT 0 AS created;
--   ELSEIF p_kind='MAKEUP' AND NOT EXISTS(SELECT 1 FROM v_makeup WHERE contest_id=p_cid
--       AND problem_id=p_pid AND user_id=p_uid AND membership_id=p_mid) THEN
--     SELECT 0 AS created;
--   ELSEIF p_kind='CONTEST' AND NOT EXISTS(SELECT 1 FROM contest WHERE id=p_cid AND state='PUBLISHED'
--             AND NOW(3)>=contest_begin_time AND NOW(3)<contest_end_time FOR UPDATE) THEN
--     SELECT 0 AS created;
--   ELSE
--     INSERT INTO submit(user_id,problem_id,contest_id,submit_code_path,lang,kind,membership_id,request_id,eligible)
--       VALUES(p_uid,p_pid,p_cid,p_source,p_lang,p_kind,p_mid,p_request,p_eligible);
--     SELECT LAST_INSERT_ID() AS created;
--   END IF;
-- END$$

-- 触发器 · trg_submit_enqueue
-- -- 只对状态 6 的新提交入队，历史终态数据不会触发新评测。
-- CREATE TRIGGER trg_submit_enqueue AFTER INSERT ON submit FOR EACH ROW
-- BEGIN
--   IF NEW.status=6 THEN
--     INSERT INTO judge_job(submit_id,version_no) VALUES(NEW.id,NEW.version_no);
--   END IF;
-- END$$

-- ===== 02 必讲 | 重测、评测历史与最新结果 =====
-- 重测只允许操作非等待、非运行的提交。版本号加一且状态变为 6，触发器新增任务。正式比赛还要使旧结算失效，重算题目统计。
-- 为什么不用最后完成的任务作为最新结果？ submit.version_no 指向当前有效版本，过期任务可能更晚返回。视图按提交 ID 和版本号连接，最大耗时和最大内存可以来自两个测试点。

-- SubmissionMapper.findContest · 查询
-- -- 查找重判提交的比赛及类型
-- select contest_id,kind from submit where id=#{submissionId}

-- SubmissionMapper.contestSubmissions · 查询
-- -- 获取整场待重判的赛中提交
-- select id from submit where contest_id=#{contestId} and kind='CONTEST' order by id

-- SubmissionMapper.invalidateSettlement · 更新
-- -- 作废原结算时间
-- update contest set finalized_at=null where id=#{contestId}

-- SubmissionMapper.rejudge · 过程调用
-- -- 递增版本并刷新统计
-- CALL sp_rejudge(#{sid}, #{cid})

-- SubmissionMapper.findSubmission · 查询
-- -- 读取单次提交详情
-- select * from v_submission_detail where id=#{submissionId}

-- 存储过程 · sp_rejudge
-- -- 版本递增会触发自动入队，接下来刷新统计，不再由 Java 插入第二个任务。
-- CREATE PROCEDURE sp_rejudge(p_sid INT,p_cid INT)
-- BEGIN
--   DECLARE pid INT;
--   UPDATE submit SET version_no=version_no+1,status=6 WHERE id=p_sid AND status NOT IN(6,7);
--   IF ROW_COUNT()=1 THEN
--     SELECT problem_id INTO pid FROM submit WHERE id=p_sid;
--     CALL sp_refresh_problem_stats(pid,p_cid);
--     SELECT 1 AS queued;
--   ELSE
--     SELECT 0 AS queued;
--   END IF;
-- END$$

-- 触发器 · trg_submit_rejudge
-- -- 同时检查版本递增和状态，避免普通重试新增版本。
-- CREATE TRIGGER trg_submit_rejudge AFTER UPDATE ON submit FOR EACH ROW
-- BEGIN
--   IF NEW.version_no=OLD.version_no+1 AND NEW.status=6 THEN
--     INSERT INTO judge_job(submit_id,version_no) VALUES(NEW.id,NEW.version_no);
--   END IF;
-- END$$

-- 视图 · v_submission_detail
-- -- 关联条件同时包含提交和版本，两个 MAX 分别聚合，允许等待中的结果为空。
-- CREATE OR REPLACE VIEW v_submission_detail AS
-- SELECT s.id,s.user_id userId,s.problem_id problemId,s.contest_id contestId,s.kind,s.lang,s.status,
--  s.submit_time submitTime,s.version_no versionNo,j.diagnostic,
--  (SELECT MAX(time_ms) FROM judge_case WHERE submit_id=s.id AND version_no=s.version_no) timeMs,
--  (SELECT MAX(memory_kb) FROM judge_case WHERE submit_id=s.id AND version_no=s.version_no) memoryKb
-- FROM submit s LEFT JOIN judge_job j ON j.submit_id=s.id AND j.version_no=s.version_no;

-- 存储过程 · sp_refresh_problem_stats
-- -- problem 计次数，contest_problem 计去重人数，不能简单做两个相同的累加。
-- CREATE PROCEDURE sp_refresh_problem_stats(p_pid INT,p_cid INT)
-- BEGIN
--   DECLARE locked_id INT;
--   DECLARE total,passed_count INT;
--   SELECT id INTO locked_id FROM problem WHERE id=p_pid FOR UPDATE;
--   IF locked_id IS NULL THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='题目不存在'; END IF;
--   SELECT COUNT(*),COALESCE(SUM(status=0),0) INTO total,passed_count
--     FROM v_effective_submission WHERE problem_id=p_pid;
--   UPDATE problem SET submit_cnt=total,pass_cnt=passed_count WHERE id=p_pid;
--   IF p_cid<>0 THEN
--     UPDATE contest_problem cp LEFT JOIN v_problem_people v ON cp.contest_id=v.contest_id AND cp.problem_id=v.problem_id
--       SET cp.submit_cnt=COALESCE(v.tried,0),cp.pass_cnt=COALESCE(v.passed,0)
--       WHERE cp.contest_id=p_cid AND cp.problem_id=p_pid;
--   END IF;
-- END$$

-- ===== 03 必讲 | 多维统计与通过率 =====
-- 先筛选有效提交，再用连接内的临时表计算总览、语言、难度、算法标签、每日趋势和题目六组结果。无额外筛选的个人趋势可以读每日视图。
-- 通过次数和解题数为什么不同？ 同一题通过三次，accepted 增加三次，solved 按题目去重只增加一次。通过率除以总提交次数，NULLIF 避免分母为零。

-- StatsMapper.statistics · 过程调用
-- -- 按相同筛选条件返回六组统计数据
-- CALL sp_get_statistics(#{filter.subject}, #{filter.id}, #{filter.keyword}, #{filter.from},
--     #{filter.to}, #{filter.contestId}, #{filter.difficulty}, #{tags})

-- 存储过程 · sp_get_statistics
-- -- 临时表只属于当前数据库连接。过程正常返回或发生 SQL 异常时都要清理。
-- CREATE PROCEDURE sp_get_statistics(p_subject VARCHAR(16),p_id INT,p_keyword TEXT,p_from DATETIME(6),
--  p_to DATETIME(6),p_cid INT,p_diff INT,p_tags JSON)
-- BEGIN
--   DECLARE EXIT HANDLER FOR SQLEXCEPTION
--   BEGIN
--     DROP TEMPORARY TABLE IF EXISTS sift_stats_rows;
--     RESIGNAL;
--   END;
--   CREATE TEMPORARY TABLE sift_stats_rows AS
--     SELECT s.user_id,s.problem_id,s.status,s.submit_time,s.lang,p.difficulty
--     FROM v_effective_submission s JOIN problem p ON p.id=s.problem_id
--     WHERE ((p_subject='users' AND s.user_id=p_id)
--       OR (p_subject='teams' AND EXISTS(SELECT 1 FROM membership m
--           WHERE m.id=s.membership_id AND m.group_id=p_id AND m.left_at IS NULL))
--       OR (p_subject='problems' AND s.problem_id=p_id)
--       OR (p_subject='contests' AND s.contest_id=p_id AND s.kind='CONTEST'))
--       AND p.title LIKE CONCAT('%',p_keyword,'%')
--       AND (p_from IS NULL OR s.submit_time>=p_from) AND (p_to IS NULL OR s.submit_time<p_to)
--       AND (p_cid IS NULL OR s.contest_id=p_cid) AND (p_diff IS NULL OR p.difficulty=p_diff)
--       AND NOT EXISTS(SELECT 1 FROM JSON_TABLE(p_tags,'$[*]' COLUMNS(tag INT PATH '$')) t
--                      WHERE NOT EXISTS(SELECT 1 FROM label WHERE problem_id=p.id AND algorithm_id=t.tag));
--   SELECT COUNT(*) submissions,COUNT(IF(status=0,1,NULL)) accepted,COUNT(DISTINCT IF(status=0,problem_id,NULL)) solved,
--     COUNT(DISTINCT user_id) tried,COUNT(DISTINCT IF(status=0,user_id,NULL)) passed,
--     SUM(status=0)/NULLIF(COUNT(*),0) passRate FROM sift_stats_rows;
--   SELECT lang,COUNT(*) amount FROM sift_stats_rows GROUP BY lang ORDER BY lang;
--   SELECT difficulty,COUNT(DISTINCT problem_id) solved FROM sift_stats_rows WHERE status=0 GROUP BY difficulty;
--   SELECT a.title,COUNT(DISTINCT l.problem_id) solved FROM label l JOIN algorithm a ON a.id=l.algorithm_id
--     WHERE l.problem_id IN(SELECT problem_id FROM sift_stats_rows WHERE status=0) GROUP BY a.id;
--   IF p_subject='users' AND p_keyword='' AND p_from IS NULL AND p_to IS NULL AND p_cid IS NULL
--     AND p_diff IS NULL AND JSON_LENGTH(p_tags)=0 THEN
--     SELECT stat_date label,submit_count submissions,accepted_count accepted FROM v_user_daily_stats
--       WHERE user_id=p_id ORDER BY stat_date;
--   ELSE
--     SELECT DATE(submit_time) label,COUNT(*) submissions,SUM(status=0) accepted FROM sift_stats_rows
--       GROUP BY DATE(submit_time) ORDER BY label;
--   END IF;
--   SELECT problem_id problemId,COUNT(*) submissions,SUM(status=0) accepted,COUNT(DISTINCT user_id) tried,
--     COUNT(DISTINCT IF(status=0,user_id,NULL)) passed,MIN(IF(status=0,submit_time,NULL)) firstAc
--     FROM sift_stats_rows GROUP BY problem_id ORDER BY problem_id;
--   DROP TEMPORARY TABLE sift_stats_rows;
-- END$$

-- 视图 · v_effective_submission
-- -- 有效练习、比赛和补题提交
-- CREATE OR REPLACE VIEW v_effective_submission AS
-- SELECT s.id,s.user_id,s.problem_id,s.contest_id,s.submit_time,s.lang,s.status,s.kind,s.membership_id
-- FROM submit s WHERE s.eligible=1 AND s.status BETWEEN 0 AND 5
--  AND (s.contest_id IS NULL OR EXISTS (
--    SELECT 1 FROM register r JOIN contest c ON c.id=r.contest_id
--    WHERE r.user_id=s.user_id AND r.contest_id=s.contest_id AND r.state='APPROVED'
--      AND c.state IN ('PUBLISHED','ARCHIVED')));

-- 视图 · v_user_daily_stats
-- -- 用户每日提交与解题统计
-- CREATE OR REPLACE VIEW v_user_daily_stats AS
-- SELECT user_id,DATE(submit_time) stat_date,COUNT(*) submit_count,SUM(status=0) accepted_count,
--  COUNT(DISTINCT IF(status=0,problem_id,NULL)) solved_count
-- FROM v_effective_submission GROUP BY user_id,DATE(submit_time);

-- ===== 04 重点 | 保存题目、标签和批量测试点 =====
-- 题目与算法标签通过 label 多对多关联。Java 保存题面及输入输出文件，SQL 用 JSON_TABLE 把标签或测试点数组转换成多行。替换时按样例或隐藏点分组删除再写入。
-- 为何要单独保存测试点序号？ 测试点 ID 标识一条记录，seq 表示题内执行顺序。UNIQUE(problem_id,seq) 保证同题序号唯一。Java 为隐藏点序号加 10000，与样例分开。

-- ProblemMapper.lockProblem · 查询
-- -- 锁定题目供修改检查
-- select creator from problem where id=#{problemId} and deleted_at is null for update

-- ProblemMapper.countSubmissions · 查询
-- -- 判断题目是否已有提交
-- select count(*) from submit where problem_id=#{problemId}

-- ProblemMapper.countPublishedEntries · 查询
-- -- 判断题目是否被非草稿比赛引用
-- select count(*) from contest_problem cp
--     join contest c on cp.contest_id=c.id
--     where cp.problem_id=#{problemId}
--     and c.state<>'DRAFT'

-- ProblemMapper.countHiddenCases · 查询
-- -- 统计隐藏测试点
-- select count(*) from test_case where problem_id=#{problemId} and is_sample=0

-- ProblemMapper.saveProblem · 过程调用
-- -- 保存题目及标签
-- CALL sp_save_problem(#{pid}, #{creator}, #{title}, #{path}, #{published}, #{difficulty}, #{timeMs}, #{memoryMb}, #{tags})

-- ProblemMapper.replaceCases · 过程调用
-- -- 批量替换样例或隐藏测试点
-- CALL sp_replace_cases(#{pid}, #{sample}, #{points})

-- ProblemMapper.hiddenCases · 查询
-- -- 读取隐藏测试点，序号还原
-- select seq-10000 seq,input_path,output_path
--     from test_case
--     where problem_id=#{problemId}
--     and is_sample=0
--     order by seq

-- 存储过程 · sp_save_problem
-- -- 保存题目及标签
-- CREATE PROCEDURE sp_save_problem(p_id INT,p_creator INT,p_title VARCHAR(20),p_path VARCHAR(100),
--  p_public BOOLEAN,p_diff INT,p_ms INT,p_mb INT,p_tags JSON)
-- BEGIN
--   IF p_id IS NULL THEN
--     INSERT INTO problem(creator,title,desc_path,is_public,difficulty,time_ms,memory_mb)
--       VALUES(p_creator,p_title,p_path,p_public,p_diff,p_ms,p_mb);
--     SET p_id=LAST_INSERT_ID();
--   ELSE
--     IF NOT EXISTS(SELECT 1 FROM problem WHERE id=p_id AND creator=p_creator AND deleted_at IS NULL FOR UPDATE) THEN
--       SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='题目不存在或作者不符';
--     END IF;
--     UPDATE problem SET title=p_title,desc_path=p_path,is_public=p_public,difficulty=p_diff,time_ms=p_ms,memory_mb=p_mb
--       WHERE id=p_id AND creator=p_creator AND deleted_at IS NULL;
--     DELETE FROM label WHERE problem_id=p_id;
--   END IF;
--   INSERT INTO label(problem_id,algorithm_id)
--     SELECT p_id,t.tag FROM JSON_TABLE(p_tags,'$[*]' COLUMNS(tag INT PATH '$')) t;
--   SELECT p_id AS problemId;
-- END$$

-- 存储过程 · sp_replace_cases
-- -- 批量替换样例或隐藏测试点
-- CREATE PROCEDURE sp_replace_cases(p_id INT,p_sample BOOLEAN,p_rows JSON)
-- BEGIN
--   DELETE FROM test_case WHERE problem_id=p_id AND is_sample=p_sample;
--   INSERT INTO test_case(problem_id,seq,is_sample,input_path,output_path)
--     SELECT p_id,t.seq,p_sample,t.infile_path,t.outfile_path FROM JSON_TABLE(p_rows,'$[*]' COLUMNS(
--       seq INT PATH '$.seq',infile_path VARCHAR(100) PATH '$.input',outfile_path VARCHAR(100) PATH '$.output')) t;
-- END$$

-- 触发器 · trg_problem_before_edit
-- -- 阻止修改已使用题目的题面和限制，允许逻辑删除
-- CREATE TRIGGER trg_problem_before_edit BEFORE UPDATE ON problem FOR EACH ROW
-- BEGIN
--   IF (NEW.title<>OLD.title OR NEW.desc_path<>OLD.desc_path OR NEW.difficulty<>OLD.difficulty
--       OR NEW.time_ms<>OLD.time_ms OR NEW.memory_mb<>OLD.memory_mb)
--      AND (EXISTS(SELECT 1 FROM submit WHERE problem_id=OLD.id)
--        OR EXISTS(SELECT 1 FROM contest_problem cp JOIN contest c ON c.id=cp.contest_id
--                  WHERE cp.problem_id=OLD.id AND c.state<>'DRAFT')) THEN
--     SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='已使用的题目不可修改';
--   END IF;
-- END$$

-- ===== 05 重点 | 题库筛选、比赛访问和补题 =====
-- 先判断可见性，再按难度、标题、标签和通过情况筛选。封榜期间对普通用户隐藏统计。补题按当前成员期间和正式比赛是否通过判断。
-- 知道题目 ID 能否直接读取隐藏点？ 视图负责聚合展示字段，访问检查由 SQL 条件和 Service 共同完成。隐藏点管理走管理员接口。

-- ProblemMapper.countFrozenContests · 查询
-- -- 检查是否有比赛封榜
-- select count(*) from contest c where c.state='PUBLISHED' and now(3)>=timestampadd(minute,-c.frozen_time,c.contest_end_time)
--     and now(3)<c.contest_end_time

-- ProblemMapper.authorizedContest · 查询
-- -- 检查比赛访问授权
-- select c.group_id,g.captain_id from contest c
--     join register r on r.contest_id=c.id
--     left join `group` g on g.id=c.group_id
--     where c.id=#{contestId}
--     and r.user_id=#{userId}
--     and r.state='APPROVED'
--     and c.state in ('PUBLISHED','ARCHIVED')
--     and now(3)>=c.contest_begin_time

-- ProblemMapper.problems · 动态 SQL，保留 MyBatis 标签
-- <!-- 查询题库或单题，计算权限和通过状态 -->
-- select * from (
-- select p.id,p.title,p.creator creatorId,p.difficulty,p.is_public isPublic,p.time_ms timeMs,p.memory_mb memoryMb,
-- p.tags,if(#{frozen},null,p.submit_cnt) submitCount,if(#{frozen},null,p.pass_rate) passRate,
-- exists(select 1 from v_effective_submission s where s.user_id=#{uid} and s.problem_id=p.id and s.status=0) passed
-- from v_problem_detail p where (p.deleted_at is null or #{contestId} is not null)
-- and (p.is_public=1 or p.creator=#{uid} or exists(
-- select 1 from contest_problem cp join contest c on cp.contest_id=c.id join register r on c.id=r.contest_id
-- where cp.problem_id=p.id and r.user_id=#{uid} and r.state='APPROVED' and c.state in ('PUBLISHED','ARCHIVED') and now(3)>=c.contest_begin_time
-- and (c.is_public=1 or exists(select 1 from `group` g left join membership m on m.group_id=g.id and m.active_user=#{uid}
-- where g.id=c.group_id and g.deleted_at is null and (g.captain_id=#{uid} or m.id=r.membership_id)))))
-- <if test="pid!=null">and p.id=#{pid}</if>
-- <if test="contestId!=null">and exists(select 1 from contest_problem cp where cp.contest_id=#{contestId} and cp.problem_id=p.id)</if>
-- <if test="keyword!=null">and p.title like concat('%',#{keyword},'%')</if>
-- <if test="difficulty!=null">and p.difficulty=#{difficulty}</if>
-- <if test="creatorId!=null">and p.creator=#{creatorId}</if>
-- <foreach collection="tagIds" item="t" nullable="true">and exists(select 1 from label where problem_id=p.id and algorithm_id=#{t})</foreach>
-- ) q
-- <if test="passed!=null">where passed=#{passed}</if>
-- order by <choose><when test="sort=='passRate'">passRate</when><when test="sort=='difficulty'">difficulty</when><when test="sort=='submitCount'">submitCount</when><otherwise>id</otherwise></choose>
-- <if test="order=='desc'">desc</if>,id

-- ProblemMapper.findDescription · 查询
-- -- 读取题面文件路径
-- select desc_path from problem where id=#{problemId}

-- ProblemMapper.listAccessContests · 查询
-- -- 查找有权访问该题的比赛
-- select c.id,now(3)<c.contest_end_time running
--     from contest c
--     join contest_problem cp on cp.contest_id=c.id
--     join register r on r.contest_id=c.id
--     where cp.problem_id=#{problemId}
--     and r.user_id=#{userId}
--     and r.state='APPROVED'
--     and c.state in ('PUBLISHED','ARCHIVED')
--     and now(3)>=c.contest_begin_time
--     and (c.is_public=1 or exists(select 1
--     from membership m
--     where m.id=r.membership_id
--     and m.active_user=r.user_id) or exists(select 1
--     from `group` g
--     where g.id=c.group_id
--     and g.captain_id=r.user_id))

-- ProblemMapper.countMakeups · 查询
-- -- 检查补题权限
-- select count(*) from v_makeup where user_id=#{userId} and problem_id=#{problemId}

-- ProblemMapper.listMakeups · 查询
-- -- 按条件筛选个人补题任务
-- select v.contest_id contestId,v.problem_id problemId,p.title,p.difficulty,v.done_at doneAt,v.done_at is not null done
--     from v_makeup v
--     join problem p on p.id=v.problem_id
--     where v.user_id=#{userId}
--     and (#{contestId} is null or v.contest_id=#{contestId})
--     and (#{difficulty} is null or p.difficulty=#{difficulty})
--     order by v.contest_id desc,p.id

-- ProblemMapper.tagIds · 查询
-- -- 查找题目关联的标签 ID
-- select algorithm_id from label where problem_id=#{problemId}

-- 视图 · v_problem_detail
-- -- 题目标签与通过率
-- CREATE OR REPLACE VIEW v_problem_detail AS
-- SELECT p.id,p.creator,p.title,p.difficulty,p.is_public,p.time_ms,p.memory_mb,p.deleted_at,
--        p.submit_cnt,p.pass_cnt/NULLIF(p.submit_cnt,0) pass_rate,
--        (SELECT GROUP_CONCAT(a.title ORDER BY a.id) FROM algorithm a
--         JOIN label l ON l.algorithm_id=a.id WHERE l.problem_id=p.id) tags
-- FROM problem p;

-- 视图 · v_makeup
-- -- 当前成员的补题进度
-- CREATE VIEW v_makeup AS
--  SELECT r.user_id,r.contest_id,cp.problem_id,r.membership_id,MIN(s.submit_time) AS done_at
--  FROM `register` r JOIN contest c ON c.id=r.contest_id
--  JOIN membership m ON m.id=r.membership_id AND m.group_id=c.group_id AND m.left_at IS NULL
--  JOIN contest_problem cp ON cp.contest_id=c.id
--  LEFT JOIN v_first f ON f.contest_id=c.id AND f.user_id=r.user_id AND f.problem_id=cp.problem_id
--  LEFT JOIN submit s ON s.contest_id=c.id AND s.user_id=r.user_id AND s.problem_id=cp.problem_id
--  AND s.kind='MAKEUP' AND s.status=0 AND s.eligible=1 AND s.membership_id=m.id
--  WHERE r.state='APPROVED' AND c.state IN ('PUBLISHED','ARCHIVED') AND c.makeup_open=1 AND f.id IS NULL
--  GROUP BY r.user_id,r.contest_id,cp.problem_id,r.membership_id;

-- ===== 06 重点 | 团队每日积分与比赛统计 =====
-- 递归 CTE 生成日期，先找成员在对应入队期间每道题首次通过的时间，再按每天结束时的有效成员计算平均积分。
-- 为什么不能直接拿今天的团队名单统计历史？ 入队和退队都会改变分母。每日积分按当日有效成员统计，当前成员榜按现有关系统计。

-- StatsMapper.dailyPoints · 查询
-- -- 递归生成日期并计算在队成员日均积分
-- with recursive days as (
--     select cast(#{begin} as date) d union all select d+interval 1 day from days where d<#{end}
--   ), solved as (
--     select s.membership_id mid,p.id pid,10*p.difficulty score,min(s.submit_time) ac
--     from v_effective_submission s join problem p on p.id=s.problem_id join membership m on m.id=s.membership_id
--     where m.group_id=#{groupId} and s.status=0
--     group by s.membership_id,p.id
--   ), per_member as (
--     select d,m.user_id,coalesce(sum(s.score),0) points from days
--     join membership m on m.group_id=#{groupId} and m.joined_at<d+interval 1 day
--     and (m.left_at is null or m.left_at>=d+interval 1 day)
--     left join solved s on s.mid=m.id and s.ac<d+interval 1 day
--     group by d,m.user_id
--   )
--   select d label,avg(points) averagePoints,count(*) members from per_member group by d order by d

-- StatsMapper.makeupTotals · 查询
-- -- 查询补题总量与完成量
-- select count(*) total,count(done_at) done from v_makeup where user_id=#{userId}

-- StatsMapper.teamContests · 查询
-- -- 汇总团队各场比赛和补题数据
-- select c.id,c.title,avg(l.solved) averageSolved,avg(l.penalty) averagePenalty,
--   (select count(*) from v_makeup m where m.contest_id=c.id) requiredCount,
--   (select count(done_at) from v_makeup m where m.contest_id=c.id) doneCount
--   from contest c left join v_live_rank l on l.contest_id=c.id where c.group_id=#{groupId}
--   and c.state in ('PUBLISHED','ARCHIVED') and c.contest_end_time<=now(3)
--   and c.contest_end_time>=#{from} and c.contest_end_time<#{to}
--     group by c.id
--     order by c.contest_end_time desc

-- StatsMapper.contestTotals · 查询
-- -- 汇总比赛人数与平均罚时
-- select count(*) approved,avg(penalty) averagePenalty from v_live_rank where contest_id=#{contestId}

-- 视图 · v_team_score
-- -- 当前入队期间的积分
-- CREATE VIEW v_team_score AS
--  SELECT m.group_id,m.user_id,COALESCE(SUM(CASE p.difficulty WHEN 1 THEN 10 WHEN 2 THEN 20 WHEN 3 THEN 30 ELSE 0 END),0) points
--  FROM membership m LEFT JOIN problem p ON EXISTS (
--  SELECT 1 FROM submit s LEFT JOIN `register` r ON r.user_id=s.user_id AND r.contest_id=s.contest_id
--  LEFT JOIN contest c ON c.id=s.contest_id
--  WHERE s.membership_id=m.id AND s.problem_id=p.id AND s.status=0 AND s.eligible=1
--  AND (s.contest_id IS NULL OR (r.state='APPROVED' AND c.state IN ('PUBLISHED','ARCHIVED'))))
--  WHERE m.left_at IS NULL GROUP BY m.group_id,m.user_id;

-- 视图 · v_live_rank
-- -- 每位选手的通过数和总罚时
-- CREATE VIEW v_live_rank AS
--  SELECT r.contest_id,r.user_id,COUNT(p.problem_id) solved,COALESCE(SUM(p.minutes_used),0) penalty
--  FROM `register` r LEFT JOIN v_penalty p ON p.contest_id=r.contest_id AND p.user_id=r.user_id
--  JOIN contest c ON c.id=r.contest_id
--  WHERE r.state='APPROVED' AND c.state IN ('PUBLISHED','ARCHIVED')
--  GROUP BY r.contest_id,r.user_id;

-- ===== 07 备查 | 身份、权限与封榜检查 =====
-- 会话先检查账号状态。团队成员检查包含队长；队长检查只匹配未删除团队的 captain_id。封榜起点包含在窗口内，比赛结束时窗口关闭。
-- 成员就一定能审核申请吗？ 普通成员可以查看授权范围内的数据，审批要求当前用户为该队负责人。COUNT 返回 0 或 1，由 Java 转为布尔值。

-- CommonMapper.findSessionUser · 查询
-- -- 从会话账号核对角色、状态及凭据
-- select id,role,status,pwd from user where id=#{userId} and deleted_at is null and status<>2

-- CommonMapper.countMembership · 查询
-- -- 验证当前团队成员身份
-- select count(*) from `group` g left join student s on s.group_id=g.id
--     and s.user_id=#{userId}
--     where g.id=#{groupId}
--     and g.deleted_at is null
--     and (g.captain_id=#{userId} or s.user_id is not null)

-- CommonMapper.countCaptain · 查询
-- -- 验证当前队长身份
-- select count(*) from `group` where id=#{groupId} and captain_id=#{userId} and deleted_at is null

-- CommonMapper.freezeWindow · 公共片段，拼接后使用
-- -- 判断是否处在封榜时段
-- c.state='PUBLISHED' and now(3)>=timestampadd(minute,-c.frozen_time,c.contest_end_time)
--     and now(3)<c.contest_end_time

-- CommonMapper.countFrozenContests · 查询
-- -- 判断是否需限制公开统计
-- select count(*) from contest c where c.state='PUBLISHED' and now(3)>=timestampadd(minute,-c.frozen_time,c.contest_end_time)
--     and now(3)<c.contest_end_time

-- ===== 08 备查 | 自增 ID、审计与消息去重 =====
-- LAST_INSERT_ID() 读取当前连接生成的自增 ID。写审计时由 Java 传入真实操作人，消息使用业务事件键。
-- 为什么不能用 MAX(id)？ 其他连接可能在这期间写入新行。获取自增值应与插入保持同一连接。

-- CommonMapper.lastInsertId · 查询
-- -- 获取当前连接上次生成的自增 ID
-- select last_insert_id()

-- CommonMapper.insertAudit · 插入
-- -- 记录操作者、动作、对象与说明
-- insert into audit_log(actor_id,action,target,detail) values(#{actorId},#{action},#{target},#{detail})

-- CommonMapper.insertMessage · 插入
-- -- 按事件向用户发送通知并去重
-- insert into message(reciver,kind,event_key,content,target_id)
--     values(#{userId},#{kind},#{eventKey},#{content},#{targetId})
--     on duplicate key update id=id

-- ===== 09 备查 | 提交列表和源码归属 =====
-- 提交列表按条件过滤。查看详情与查看源码的权限分开，源码文件只允许提交者本人读取。
-- 管理员能直接读源码吗？ 项目的源码接口仍校验提交者身份，查看其他人的详情不会返回诊断信息。

-- SubmissionMapper.submissionView · 公共片段，拼接后使用
-- -- 公共提交列表字段
-- select s.id,s.user_id userId,s.problem_id problemId,s.contest_id contestId,s.kind,s.lang,s.status,s.submit_time submitTime,s.version_no versionNo
--     from submit s

-- SubmissionMapper.listSubmissions · 查询
-- -- 按用户、题目、比赛等检索提交
-- select s.id,s.user_id userId,s.problem_id problemId,s.contest_id contestId,s.kind,s.lang,s.status,s.submit_time submitTime,s.version_no versionNo
--     from submit s where s.user_id=#{userId}
--     and (#{problemId} is null or s.problem_id=#{problemId})
--     and (#{contestId} is null or s.contest_id=#{contestId})
--     and (#{kind} is null or kind=#{kind})
--     and (#{status} is null or status=#{status})
--     and (#{language} is null or lang=#{language})
--     order by s.id desc

-- SubmissionMapper.sourceKey · 查询
-- -- 查询源码路径和提交者
-- select user_id,submit_code_path from submit where id=#{submissionId}

-- ===== 10 备查 | 题目维护、算法标签和题解 =====
-- 题目和题解以删除时间标识逻辑删除，标签字典使用物理删除。题解正文存储在文件中。
-- 为什么需要 label 表？ 一道题可包含多个标签，一个标签也会关联多道题。复合主键防止同一题重复绑定相同标签。

-- ProblemMapper.deleteProblem · 更新
-- -- 逻辑删除题目
-- update problem set deleted_at=now(3) where id=#{problemId} and (creator=#{userId} or #{role}=2)

-- ProblemMapper.listTags · 查询
-- -- 查询算法标签
-- select id,title from algorithm order by id

-- ProblemMapper.insertTag · 插入
-- -- 创建标签
-- insert into algorithm(title) values(#{title})

-- ProblemMapper.updateTag · 更新
-- -- 重命名标签
-- update algorithm set title=#{title} where id=#{tagId}

-- ProblemMapper.deleteTag · 删除
-- -- 物理删除标签
-- delete from algorithm where id=#{tagId}

-- ProblemMapper.listTutorials · 查询
-- -- 查询题解列表
-- select id,creator,tutorial_path,publish_time publishTime
--     from tutorial
--     where problem_id=#{problemId}
--     and deleted_at is null
--     order by id desc

-- ProblemMapper.insertTutorial · 插入
-- -- 发布题解，保存正文路径
-- insert into tutorial(problem_id,creator,tutorial_path,publish_time)
--     values(#{problemId},#{userId},#{bodyKey},now(3))

-- ProblemMapper.tutorialProblem · 查询
-- -- 查询题解归属和作者
-- select problem_id from tutorial where id=#{tutorialId}

-- ProblemMapper.updateTutorial · 更新
-- -- 更新题解正文路径
-- update tutorial set tutorial_path=#{bodyKey}
--     where id=#{tutorialId}
--     and creator=#{userId}
--     and deleted_at is null

-- ProblemMapper.deleteTutorial · 更新
-- -- 逻辑删除题解
-- update tutorial set deleted_at=now(3) where id=#{tutorialId} and (creator=#{userId} or #{role}=2)
