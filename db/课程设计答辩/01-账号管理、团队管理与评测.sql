-- SIFT 课程设计答辩 账号管理 · 团队管理 · 评测
-- 9 组功能 · 67 项 Mapper SQL（含公共片段）· 5 个视图 · 7 个存储过程 · 5 个触发器
-- 选择已初始化的 MySQL 8 测试库后执行。只有第一部分的 SELECT 和 WITH 查询会执行。
-- 第二部分为按优先级编排的源码，逐行注释，包含参数、动态标签与数据库对象定义。

-- 01 评测：先看真实队列。左连接保留没有测试点的等待任务。
SELECT j.submit_id, j.version_no, j.status, j.attempt, j.node_id,
       COUNT(c.case_id) AS cases_recorded,
       MAX(c.time_ms) AS max_ms, MAX(c.memory_kb) AS max_kb
FROM judge_job j LEFT JOIN judge_case c
  ON c.submit_id=j.submit_id AND c.version_no=j.version_no
GROUP BY j.submit_id,j.version_no,j.status,j.attempt,j.node_id
ORDER BY j.submit_id DESC,j.version_no DESC LIMIT 8;

-- 模拟节点返回结果时的归属检查。第 1 次尝试的旧结果应为 0，第 2 次应为 1。
WITH returned AS (
  SELECT 1 AS attempt, 9 AS node_id UNION ALL SELECT 2, 10
), current_job AS (
  SELECT 2 AS attempt, 10 AS node_id, 7 AS status, NOW(3)+INTERVAL 60 SECOND AS lease_until
)
SELECT r.attempt, r.node_id,
       (j.attempt=r.attempt AND j.node_id=r.node_id AND j.status=7 AND j.lease_until>NOW(3)) AS can_finish
FROM returned r CROSS JOIN current_job j ORDER BY r.attempt;

-- 02 团队：检查两个位置的当前团队是否一致。<=> 可以比较 NULL，正常应为 0。
SELECT COUNT(*) AS inconsistent_students
FROM student s LEFT JOIN membership m ON m.active_user=s.user_id
WHERE NOT (s.group_id <=> m.group_id);

-- 以团队为单位统计当前学生人数，不输出姓名和学号。
SELECT group_id,COUNT(*) AS active_students
FROM v_team_member GROUP BY group_id ORDER BY group_id LIMIT 8;

-- 03 账号：查看有效账号角色分布与登录结果，只输出汇总。
SELECT role,COUNT(*) AS users_in_role FROM v_user_detail GROUP BY role ORDER BY role;
SELECT result,COUNT(*) AS attempts FROM login_log GROUP BY result ORDER BY result;

-- 第二部分　业务 SQL 及数据库对象源码

-- ===== 01 必讲 | 多节点评测与结果回写 =====
-- 评测节点先领取任务，提交事务后才运行代码。执行结束时重新开事务，按提交、版本、尝试次数、节点和租约校验归属，再写入测试点、任务和提交状态。
-- 为什么两个节点不会领到同一个任务？ 领取过程用 FOR UPDATE SKIP LOCKED 跳过已锁定的任务。队列开关使用共享锁，两个节点可以同时读取。idx_job_claim(status,queued_at,submit_id) 支持按排队时间选取任务。

-- JudgeMapper.claimJob · 过程调用
-- -- 领取并锁定一个排队任务，分配节点和租约
-- CALL sp_claim_judge_job(#{nodeName})

-- JudgeMapper.listCases · 查询
-- -- 按序读取测试点和文件路径
-- select id,input_path,output_path from test_case where problem_id=#{problemId} order by seq

-- JudgeMapper.finishJob · 过程调用
-- -- 校验租约、批量写入逐点结果、处理重试和最终状态
-- CALL sp_finish_judge_job(#{sid}, #{version}, #{attempt}, #{node}, #{verdict}, #{cases})

-- 存储过程 · sp_claim_judge_job
-- -- 先用 FOR SHARE 检查开关，再锁住一条可领取任务。Java 在领取事务提交后调用评测服务。
-- CREATE PROCEDURE sp_claim_judge_job(p_node VARCHAR(60))
-- BEGIN
--   DECLARE is_paused INT DEFAULT 1;
--   DECLARE sid,ver,nid,locked_id INT;
--   SELECT paused INTO is_paused FROM queue_control WHERE id=1 FOR SHARE;
--   IF is_paused=0 THEN
--     SELECT id INTO nid FROM judge_node WHERE node_name=p_node;
--     IF nid IS NOT NULL THEN
--       SELECT submit_id,version_no INTO sid,ver FROM judge_job FORCE INDEX(idx_job_claim)
--         WHERE status=6 ORDER BY queued_at,submit_id LIMIT 1 FOR UPDATE SKIP LOCKED;
--     END IF;
--   END IF;
--   IF sid IS NOT NULL THEN
--     SELECT s.id INTO locked_id FROM submit s
--       WHERE s.id=sid AND s.version_no=ver AND s.status=6 FOR UPDATE;
--     IF locked_id IS NULL THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='评测任务与提交版本不符'; END IF;
--     UPDATE judge_job SET status=7,attempt=attempt+1,node_id=nid,started_at=NOW(3),
--       lease_until=NOW(3)+INTERVAL 60 SECOND,diagnostic=NULL
--       WHERE submit_id=sid AND version_no=ver;
--     UPDATE submit SET status=7 WHERE id=sid;
--   END IF;
--   SELECT s.id,s.version_no,j.node_id,j.attempt,s.problem_id,s.contest_id,s.lang,s.submit_code_path,p.time_ms,p.memory_mb
--     FROM submit s JOIN problem p ON p.id=s.problem_id JOIN judge_job j ON j.submit_id=s.id AND j.version_no=s.version_no
--     WHERE s.id=sid AND j.version_no=ver FOR UPDATE OF s,j;
-- END$$

-- 存储过程 · sp_finish_judge_job
-- -- 找不到仍有效的租约就退出。测试点结果通过 JSON_TABLE 批量落库，系统故障走重试分支。
-- CREATE PROCEDURE sp_finish_judge_job(p_sid INT,p_ver INT,p_attempt INT,p_node INT,p_verdict INT,p_cases JSON)
-- finish: BEGIN
--   DECLARE pid,cid,outcome INT;
--   DECLARE hint VARCHAR(1000);
--   SELECT s.problem_id,s.contest_id INTO pid,cid FROM judge_job j JOIN submit s
--     ON s.id=j.submit_id AND s.version_no=j.version_no
--     WHERE j.submit_id=p_sid AND j.version_no=p_ver AND j.attempt=p_attempt AND j.node_id=p_node
--       AND j.lease_until>NOW(3) AND j.status=7 AND s.status=7 FOR UPDATE;
--   IF pid IS NULL THEN LEAVE finish; END IF;
--   IF p_verdict NOT IN (0,1,2,3,4,5,8) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='无效评测状态'; END IF;
--   SET outcome=IF(p_verdict=8 AND p_attempt<3,6,p_verdict);
--   IF p_verdict<>8 THEN
--     INSERT INTO judge_case(submit_id,version_no,case_id,status,time_ms,memory_kb)
--       SELECT p_sid,p_ver,t.cid,t.verdict,t.ms,t.kb FROM JSON_TABLE(p_cases,'$[*]' COLUMNS(
--         cid INT PATH '$.caseId',verdict INT PATH '$.status',ms INT PATH '$.timeMs',kb INT PATH '$.memoryKb')) t
--         JOIN test_case tc ON tc.id=t.cid AND tc.problem_id=pid;
--     IF ROW_COUNT()<>JSON_LENGTH(p_cases) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='测试点不属于该题'; END IF;
--   END IF;
--   SET hint=CASE outcome WHEN 8 THEN '隔离评测服务异常，请联系管理员重测'
--     WHEN 5 THEN '编译失败，请检查语法及入口类' WHEN 0 THEN NULL WHEN 6 THEN NULL
--     ELSE CONCAT('首个失败点 #',JSON_LENGTH(p_cases)) END;
--   UPDATE judge_job SET status=outcome,lease_until=NULL,finished_at=IF(outcome=6,NULL,NOW(3)),diagnostic=hint
--     WHERE submit_id=p_sid AND version_no=p_ver;
--   UPDATE submit SET status=outcome WHERE id=p_sid AND version_no=p_ver;
--   IF outcome<>6 THEN CALL sp_refresh_problem_stats(pid,cid); END IF;
-- END$$

-- 触发器 · trg_judge_finish_notify
-- -- 有效租约内完成评测时发送通知
-- CREATE TRIGGER trg_judge_finish_notify AFTER UPDATE ON judge_job FOR EACH ROW
-- BEGIN
--   IF OLD.status=7 AND OLD.lease_until>NOW(3) AND NEW.status IN (0,1,2,3,4,5,8) THEN
--     INSERT INTO message(reciver,kind,event_key,content,target_id)
--       SELECT user_id,'RESULT',CONCAT('job-',NEW.submit_id,'-',NEW.version_no),
--              CONCAT('提交 #',NEW.submit_id,' 已评测，状态 ',NEW.status),NEW.submit_id
--       FROM submit WHERE id=NEW.submit_id AND version_no=NEW.version_no
--       ON DUPLICATE KEY UPDATE id=message.id;
--   END IF;
-- END$$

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

-- ===== 02 必讲 | 入队审批与成员关系同步 =====
-- 学生提交申请，队长审核。批准后 sp_review_application 调用 sp_join_team，写入 membership，触发器同步 student.group_id。拒绝只更新申请并发送通知。
-- 两名队长同时批准同一学生怎么办？ 按学生和团队加锁，再检查团队人数和学生状态。active_user 生成列对在队学生取 user_id，离队后取 NULL，唯一索引防止同时存在两段有效关系。入队还会关闭其他待审申请。

-- TeamMapper.lockStudent · 查询
-- -- 锁定并检查学生资格
-- select s.group_id,u.status from student s
--     join user u on s.user_id=u.id
--     where s.user_id=#{userId}
--     and u.role=0
--     and u.deleted_at is null for update

-- TeamMapper.lockActiveTeam · 查询
-- -- 申请前锁定有效团队
-- select id from `group` where id=#{groupId} and deleted_at is null for update

-- TeamMapper.insertApplication · 插入
-- -- 提交入队申请
-- insert into group_apply(group_id,user_id) values(#{groupId},#{userId})

-- TeamMapper.pendingApplications · 查询
-- -- 列出待审核申请和学生资料
-- select a.id,a.user_id userId,u.name,s.stu_id stuId,s.school
--     from group_apply a
--     join user u on u.id=a.user_id
--     join student s on s.user_id=u.id
--     where a.group_id=#{groupId}
--     and a.state='PENDING'
--     order by a.id

-- TeamMapper.findApplicant · 查询
-- -- 按申请和团队查申请人
-- select user_id from group_apply where id=#{applicationId} and group_id=#{groupId}

-- TeamMapper.lockCaptain · 查询
-- -- 锁定团队核对队长
-- select captain_id from `group` where id=#{groupId} and deleted_at is null for update

-- TeamMapper.countActiveMembers · 查询
-- -- 统计当前在队人数
-- select count(*) from membership where group_id=#{groupId} and left_at is null

-- TeamMapper.reviewApplication · 过程调用
-- -- 审核入队，同意时调用入队过程
-- CALL sp_review_application(#{state}, #{actor}, #{aid}, #{gid})

-- TeamMapper.joinTeam · 过程调用
-- -- 添加成员并关闭待审核申请
-- CALL sp_join_team(#{gid}, #{uid}, #{actor}, NULL)

-- 存储过程 · sp_review_application
-- -- 同意才进入入队过程。任一步失败，Spring 事务回滚申请、成员和消息。
-- CREATE PROCEDURE sp_review_application(p_state VARCHAR(16),p_actor INT,p_aid INT,p_gid INT)
-- BEGIN
--   DECLARE applicant INT;
--   SELECT user_id INTO applicant FROM group_apply WHERE id=p_aid AND group_id=p_gid AND state='PENDING' FOR UPDATE;
--   IF applicant IS NULL OR p_state NOT IN ('APPROVED','REJECTED')
--     OR NOT EXISTS(SELECT 1 FROM `group` WHERE id=p_gid AND captain_id=p_actor AND deleted_at IS NULL FOR UPDATE) THEN
--     SELECT 0 AS reviewed;
--   ELSE
--     UPDATE group_apply SET state=p_state,reviewed_at=NOW(3),reviewer=p_actor WHERE id=p_aid;
--     IF p_state='APPROVED' THEN CALL sp_join_team(p_gid,applicant,p_actor,p_aid); END IF;
--     SELECT 1 AS reviewed;
--   END IF;
-- END$$

-- 存储过程 · sp_join_team
-- -- 添加成员并关闭待审核申请
-- CREATE PROCEDURE sp_join_team(p_gid INT,p_uid INT,p_actor INT,p_application INT)
-- BEGIN
--   DECLARE mid INT;
--   DECLARE owner_id INT;
--   DECLARE available INT;
--   SELECT s.user_id INTO available FROM student s JOIN user u ON u.id=s.user_id
--     WHERE s.user_id=p_uid AND s.group_id IS NULL AND u.status<>2 AND u.role=0 AND u.deleted_at IS NULL FOR UPDATE;
--   SELECT captain_id INTO owner_id FROM `group` WHERE id=p_gid AND deleted_at IS NULL FOR UPDATE;
--   IF available IS NULL OR NOT (owner_id <=> p_actor) OR owner_id IS NULL
--     OR (SELECT COUNT(*) FROM membership WHERE group_id=p_gid AND left_at IS NULL FOR UPDATE)>=399 THEN
--     SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='团队或学生不可用';
--   END IF;
--   INSERT INTO membership(group_id,user_id) VALUES(p_gid,p_uid);
--   SET mid=LAST_INSERT_ID();
--   UPDATE group_apply SET state='CLOSED',reviewed_at=NOW(3) WHERE user_id=p_uid AND state='PENDING';
--   IF p_application IS NULL THEN
--     INSERT INTO message(reciver,kind,event_key,content,target_id)
--       VALUES(p_uid,'TEAM',CONCAT('join',mid),CONCAT('已加入团队 #',p_gid),p_gid);
--   END IF;
-- END$$

-- 触发器 · trg_application_notify
-- -- 入队审核通过或拒绝时发送通知
-- CREATE TRIGGER trg_application_notify AFTER UPDATE ON group_apply FOR EACH ROW
-- BEGIN
--   IF OLD.state='PENDING' AND NEW.state IN ('REJECTED','APPROVED') THEN
--     INSERT INTO message(reciver,kind,event_key,content,target_id)
--     VALUES(NEW.user_id,'TEAM',CONCAT(IF(NEW.state='APPROVED','approve','reject'),NEW.id),
--       IF(NEW.state='APPROVED',CONCAT('已加入团队 #',NEW.group_id),'入队申请未通过'),NEW.group_id)
--     ON DUPLICATE KEY UPDATE id=message.id;
--   END IF;
-- END$$

-- 触发器 · trg_membership_join
-- -- 补录已经结束的历史关系时不会覆盖当前团队。
-- CREATE TRIGGER trg_membership_join AFTER INSERT ON membership FOR EACH ROW
-- BEGIN
--   IF NEW.left_at IS NULL THEN
--     UPDATE student SET group_id=NEW.group_id WHERE user_id=NEW.user_id;
--   END IF;
-- END$$

-- ===== 03 必讲 | 账号注册与登录锁定 =====
-- 注册过程借用 queue_control 的单行锁，串行检查用户名与学号冲突。插入 user 后使用 LAST_INSERT_ID() 创建对应身份记录。登录时 Java 校验密码，过程写登录日志并更新账号状态。
-- 为什么登录失败也要提交事务？ 如果错误响应同时回滚，失败次数就无法累计。登录方法允许业务异常保留记录。连续三次密码错误锁定 15 分钟，成功后清零，未知账号也有日志。

-- AccountMapper.createUser · 过程调用
-- -- 创建账号及身份记录，冲突返回 0
-- CALL sp_create_user(#{username}, #{name}, #{nickname}, #{hash}, #{role}, #{identityNo}, #{school})

-- AccountMapper.lockLogin · 查询
-- -- 按用户名或学号锁定登录账号
-- select u.*,now(3) dbNow from user u left join student s on s.user_id=u.id
--     and u.role=0
--     where (u.username=#{identifier} or s.stu_id=#{identifier})
--     and deleted_at is null for update

-- AccountMapper.recordLogin · 过程调用
-- -- 记录登录日志并维护失败次数与锁定时间
-- CALL sp_record_login(#{uid}, #{key}, #{ip}, #{result})

-- AccountMapper.findUser · 查询
-- -- 查询指定账号资料
-- select id,username,name,nickname,profile,role,status,school,stuId,teacherId,rating,groupId
--   from v_user_detail u where 1=1and u.id=#{userId}

-- 存储过程 · sp_create_user
-- -- 创建账号及身份记录，冲突返回 0
-- CREATE PROCEDURE sp_create_user(p_username VARCHAR(32),p_name VARCHAR(10),p_nick VARCHAR(10),
--  p_hash VARCHAR(100),p_role INT,p_no VARCHAR(20),p_school VARCHAR(20))
-- BEGIN
--   DECLARE uid INT;
--   DECLARE sid VARCHAR(20) DEFAULT IF(p_role=0,p_no,NULL);
--   SELECT id INTO uid FROM queue_control WHERE id=1 FOR UPDATE;
--   IF p_username=sid OR EXISTS(SELECT 1 FROM user WHERE username IN(p_username,sid) FOR UPDATE)
--     OR EXISTS(SELECT 1 FROM student WHERE stu_id IN(p_username,sid) FOR UPDATE) THEN
--     SELECT 0 AS created;
--   ELSE
--     INSERT INTO user(username,name,nkname,pwd,role) VALUES(p_username,p_name,p_nick,p_hash,p_role);
--     SET uid=LAST_INSERT_ID();
--     CASE p_role
--       WHEN 0 THEN INSERT INTO student(user_id,stu_id,school) VALUES(uid,p_no,p_school);
--       WHEN 1 THEN INSERT INTO teacher(user_id,teacher_id,school) VALUES(uid,p_no,p_school);
--       WHEN 2 THEN INSERT INTO admin(user_id) VALUES(uid);
--     END CASE;
--     SELECT uid AS created;
--   END IF;
-- END$$

-- 存储过程 · sp_record_login
-- -- 认证结果由 Java 提供。失败后的锁定和日志必须保留下来。
-- CREATE PROCEDURE sp_record_login(p_uid INT,p_key VARCHAR(32),p_ip VARCHAR(45),p_result VARCHAR(24))
-- BEGIN
--   DECLARE failures INT;
--   DECLARE retry_at DATETIME(3);
--   IF p_result='SUCCESS' THEN
--     UPDATE user SET failed_count=0,locked_until=NULL,last_login_at=NOW(3),last_ip=p_ip WHERE id=p_uid;
--   ELSEIF p_uid IS NOT NULL AND p_result='BAD_CREDENTIALS' THEN
--     SELECT IF(locked_until IS NULL,failed_count+1,1) INTO failures FROM user WHERE id=p_uid FOR UPDATE;
--     IF failures>=3 THEN
--       SET retry_at=NOW(3)+INTERVAL 15 MINUTE;
--       SET p_result='LOCKED';
--     END IF;
--     UPDATE user SET failed_count=failures,locked_until=retry_at WHERE id=p_uid;
--   END IF;
--   INSERT INTO login_log(user_id,identifier,ip,result) VALUES(p_uid,p_key,p_ip,p_result);
--   SELECT p_result AS outcome,retry_at AS retryAt;
-- END$$

-- 视图 · v_user_detail
-- -- 用户资料及搜索字段
-- CREATE OR REPLACE VIEW v_user_detail AS
-- SELECT u.id,u.username,u.name,u.nkname nickname,u.profile,u.role,u.status,
--        CASE u.role WHEN 0 THEN s.school WHEN 1 THEN t.school END school,
--        IF(u.role=0,s.stu_id,NULL) stuId,IF(u.role=1,t.teacher_id,NULL) teacherId,
--        IF(u.role=0,s.rating,NULL) rating,s.group_id groupId,
--        COALESCE(s.school,t.school,'') search_school
-- FROM user u LEFT JOIN student s ON s.user_id=u.id LEFT JOIN teacher t ON t.user_id=u.id
-- WHERE u.deleted_at IS NULL;

-- ===== 04 重点 | 租约续期、故障重试与离线告警 =====
-- Java 每 10 秒探测节点，每 15 秒续租和回收超时任务。领取时的租约为 60 秒。回收只处理仍为当前版本且租约已过期的运行任务。
-- 节点失联后又返回结果怎么办？ 失效租约或旧 attempt 无法通过完成过程的条件。系统故障在同一版本最多尝试三次，未到上限回到状态 6，达到上限转为 8。

-- JudgeMapper.updateHeartbeat · 插入
-- -- 登记 Judge0 并在在线时刷新心跳
-- insert into judge_node(node_name,heartbeat_at)
--     values('Judge0',if(#{online},now(3),null))
--     on duplicate key update heartbeat_at=if(#{online},now(3),heartbeat_at)

-- JudgeMapper.insertOfflineAlert · 插入
-- -- 向管理员发送评测离线告警
-- insert into message(reciver,kind,event_key,content) select u.id,'OFFLINE',concat('Judge0-',coalesce(heartbeat_at,'never')),'隔离评测服务未连接，队列已保留'
--     from user u cross
--     join judge_node j
--     where u.role=2
--     and u.deleted_at is null
--     and j.node_name='Judge0'
--     and (heartbeat_at is null or heartbeat_at<now(3)-interval 30 second)
--     on duplicate key update content=message.content

-- JudgeMapper.renewLease · 更新
-- -- 按版本、节点及尝试次数续租
-- update judge_job set lease_until=now(3)+interval 60 second
--     where submit_id=#{submissionId}
--     and version_no=#{version}
--     and attempt=#{attempt}
--     and node_id=#{nodeId}
--     and status=7
--     and lease_until>now(3)

-- JudgeMapper.recoverExpiredJobs · 更新
-- -- 回收过期任务并同步提交状态
-- update judge_job j join submit s on s.id=j.submit_id
--     and s.version_no=j.version_no
--     set s.status=if(j.attempt>=3,8,6),j.status=if(j.attempt>=3,8,6),j.lease_until=null,j.finished_at=if(j.attempt>=3,now(3),null),j.diagnostic='节点租约已过期'
--     where j.status=7
--     and j.lease_until<=now(3)

-- 视图 · v_judge_monitor
-- -- 节点心跳、运行数与队列状态
-- CREATE OR REPLACE VIEW v_judge_monitor AS
-- SELECT n.id,n.node_name,n.heartbeat_at,IFNULL(n.heartbeat_at>=NOW(3)-INTERVAL 30 SECOND,0) online,
--  q.paused,COUNT(IF(j.status=7,1,NULL)) running_count,COUNT(IF(j.status BETWEEN 0 AND 5,1,NULL)) finished_count,
--  COUNT(IF(j.status=8,1,NULL)) failed_count
-- FROM judge_node n JOIN queue_control q ON q.id=1 LEFT JOIN judge_job j ON j.node_id=n.id
-- GROUP BY n.id,n.node_name,n.heartbeat_at,q.paused;

-- ===== 05 重点 | 退队、重新入队与团队积分 =====
-- 退队保留历史行并写入 left_at，触发器清空当前团队。再次加入会生成新 membership.id，团队积分按当前成员期间去重计算。
-- 为什么不能只保留 student.group_id？ 当前团队无法区分两次入队期间。提交保留 membership_id，才能判断成绩属于哪一段成员关系，避免重入后把旧成绩再次计入。

-- TeamMapper.lockMember · 查询
-- -- 锁定待离队学生
-- select user_id from student where user_id=#{userId} and group_id=#{groupId} for update

-- TeamMapper.lockTeam · 查询
-- -- 锁定团队信息
-- select id from `group` where id=#{groupId} for update

-- TeamMapper.countUnfinishedContests · 查询
-- -- 检查是否有未完结的团队比赛
-- select count(*) from contest where group_id=#{groupId} and state='PUBLISHED' and contest_end_time>now(3)

-- TeamMapper.endMembership · 更新
-- -- 结束当前入队期间
-- update membership set left_at=now(3) where active_user=#{userId} and group_id=#{groupId}

-- TeamMapper.deleteMemberDrafts · 更新
-- -- 逻辑删除离队成员相关比赛草稿
-- update contest set deleted_at=now(3) where group_id=#{groupId} and creator=#{userId} and state='DRAFT'

-- TeamMapper.members · 查询
-- -- 查询成员积分、排名及补题进度
-- select t.user_id userId,m.nickname,t.points,m.joined_at joinedAt,rank() over(order by t.points desc) as `rank`,
-- (select count(*) from v_makeup v where v.membership_id=m.id) total,(select count(*) from v_makeup v where v.membership_id=m.id and done_at is not null) done
-- from v_team_score t join v_team_member m on m.user_id=t.user_id and m.group_id=t.group_id
--     where t.group_id=#{gid} order by t.points desc,t.user_id

-- 触发器 · trg_membership_leave
-- -- 退队后清空学生当前团队
-- CREATE TRIGGER trg_membership_leave AFTER UPDATE ON membership FOR EACH ROW
-- BEGIN
--   IF OLD.left_at IS NULL AND NEW.left_at IS NOT NULL THEN
--     UPDATE student SET group_id=NULL WHERE user_id=OLD.user_id AND group_id=OLD.group_id;
--   END IF;
-- END$$

-- 视图 · v_team_member
-- -- 当前学生成员
-- CREATE OR REPLACE VIEW v_team_member AS
-- SELECT m.id,m.group_id,g.name group_name,m.user_id,m.joined_at,u.nkname nickname,s.stu_id
-- FROM membership m JOIN `group` g ON g.id=m.group_id
-- JOIN student s ON s.user_id=m.user_id JOIN user u ON u.id=m.user_id
-- WHERE m.left_at IS NULL AND g.deleted_at IS NULL;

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

-- ===== 06 重点 | 账号停用、注销与角色变更 =====
-- 调整高权限角色或注销前检查剩余管理员、团队和比赛关系。逻辑删除保留历史外键，触发器关闭待审核申请。
-- 禁用和注销有什么区别？ 禁用改变 status，注销写入 deleted_at。清理申请的触发条件是首次写入删除时间，普通状态修改不会触发清理。

-- AccountMapper.lockRegistration · 查询
-- -- 锁住全局单行，串行化注册及身份检查
-- select id from queue_control where id=1 for update

-- AccountMapper.lockRole · 查询
-- -- 锁定待操作账号角色
-- select role from user where id=#{userId} and deleted_at is null for update

-- AccountMapper.countOtherAdmins · 查询
-- -- 检查是否还有可用管理员
-- select count(*) from user where role=2 and status<>2 and deleted_at is null and id<>#{userId}

-- AccountMapper.countMemberships · 查询
-- -- 检查是否仍在队
-- select count(*) from membership where active_user=#{userId}

-- AccountMapper.countOwnedTeams · 查询
-- -- 检查是否仍任队长
-- select count(*) from `group` where captain_id=#{userId} and deleted_at is null

-- AccountMapper.countOpenContests · 查询
-- -- 检查未完成的赛事关联
-- select count(*) from contest c left join register r on c.id=r.contest_id
--     and r.user_id=#{userId}
--     where (c.creator=#{userId} or r.user_id is not null)
--     and c.deleted_at is null
--     and c.state in ('DRAFT','PUBLISHED')
--     and c.finalized_at is null

-- AccountMapper.updateStatus · 更新
-- -- 修改账号状态
-- update user set status=#{status} where id=#{userId} and deleted_at is null

-- AccountMapper.deleteUser · 更新
-- -- 注销账号，写删除时间
-- update user set deleted_at=now(3) where id=#{userId}

-- AccountMapper.countApplications · 查询
-- -- 检查待处理入队申请
-- select count(*) from group_apply where user_id=#{userId} and state='PENDING'

-- AccountMapper.countUsername · 查询
-- -- 检查用户名冲突
-- select count(*) from user where username=#{username}

-- AccountMapper.countStudent · 查询
-- -- 查询是否已有学生身份
-- select count(*) from student where user_id=#{userId}

-- AccountMapper.insertStudent · 插入
-- -- 新增学生身份
-- insert into student(user_id,stu_id,school) values(#{userId},#{studentNumber},#{school})

-- AccountMapper.updateStudent · 更新
-- -- 更新学生学号和学校
-- update student set stu_id=#{studentNumber},school=#{school} where user_id=#{userId}

-- AccountMapper.countTeacher · 查询
-- -- 查询是否已有教师身份
-- select count(*) from teacher where user_id=#{userId}

-- AccountMapper.insertTeacher · 插入
-- -- 新增教师身份
-- insert into teacher values(#{userId},#{teacherNumber},#{school})

-- AccountMapper.updateTeacher · 更新
-- -- 更新教师工号和学校
-- update teacher set teacher_id=#{teacherNumber},school=#{school} where user_id=#{userId}

-- AccountMapper.ensureAdmin · 插入
-- -- 确保管理员身份存在
-- insert into admin values(#{userId}) on duplicate key update user_id=user_id

-- AccountMapper.updateRole · 更新
-- -- 切换账号角色
-- update user set role=#{role} where id=#{userId}

-- 触发器 · trg_user_disable_cleanup
-- -- 逻辑删除账号时关闭待审申请
-- CREATE TRIGGER trg_user_disable_cleanup AFTER UPDATE ON user FOR EACH ROW
-- BEGIN
--   IF OLD.deleted_at IS NULL AND NEW.deleted_at IS NOT NULL THEN
--     UPDATE group_apply SET state='CLOSED',reviewed_at=NOW(3) WHERE user_id=NEW.id AND state='PENDING';
--   END IF;
-- END$$

-- ===== 07 备查 | 资料维护、改密与日志追溯 =====
-- 用户视图统一不同身份的资料字段。公共片段规定接口返回哪些列，登录日志与操作审计分别记录认证结果和业务变更。
-- 为什么视图里不放密码？ 普通资料查询只选择展示字段。改密走专用的锁定查询和 Java 密码校验，账号列表不需要读取密码散列。

-- AccountMapper.userView · 公共片段，拼接后使用
-- -- 拼接账号与学生、教师资料
-- select id,username,name,nickname,profile,role,status,school,stuId,teacherId,rating,groupId
--   from v_user_detail u where 1=1

-- AccountMapper.listUsers · 查询
-- -- 按关键词、角色、状态、学校查用户
-- select id,username,name,nickname,profile,role,status,school,stuId,teacherId,rating,groupId
--   from v_user_detail u where 1=1and (#{role} is null or u.role=#{role})
--     and (#{status} is null or u.status=#{status})
--     and concat(u.name,u.username,u.nickname) like concat('%',#{keyword},'%')
--     and u.search_school like concat('%',#{school},'%')
--     order by u.id

-- AccountMapper.updateProfile · 更新
-- -- 修改本人昵称和简介
-- update user set nkname=coalesce(#{nickname},nkname),profile=#{profile} where id=#{userId}

-- AccountMapper.updateDetails · 更新
-- -- 管理员修改姓名、昵称和简介
-- update user set name=coalesce(#{name},name),nkname=coalesce(#{nickname},nkname),profile=coalesce(#{profile},profile)
--     where id=#{userId}

-- AccountMapper.updateSchool · 动态 SQL，保留 MyBatis 标签
-- <!-- 按身份更新学生或教师学校 -->
-- update <choose><when test="student">student</when><otherwise>teacher</otherwise></choose>
--     set school=#{school}
--     where user_id=#{userId}

-- AccountMapper.lockPassword · 查询
-- -- 修改密码前锁定原密码记录
-- select pwd from user where id=#{userId} for update

-- AccountMapper.updatePassword · 更新
-- -- 写入新密码哈希
-- update user set pwd=#{passwordHash} where id=#{userId}

-- AccountMapper.listAuditLogs · 查询
-- -- 按条件查看操作审计
-- select id,actor_id actorId,action,target,detail,created_at createdAt
--     from audit_log
--     where (#{userId} is null or actor_id=#{userId})
--     and action like concat('%',#{action},'%')
--     order by id desc

-- AccountMapper.listLoginLogs · 查询
-- -- 查看登录记录
-- select id,user_id userId,identifier,ip,result,created_at createdAt
--     from login_log
--     where (#{userId} is null or user_id=#{userId})
--     order by id desc

-- ===== 08 备查 | 建队、成员检索、转让与解散 =====
-- 转让前核验目标教师。解散时遍历当前学生，复用退队操作，再关闭申请并清理草稿。
-- 解散会不会丢失历史成员？ 退队流程更新 left_at，保留历史关系。解散执行的清理语句有各自的条件。

-- TeamMapper.searchStudents · 查询
-- -- 检索学生及是否未入队
-- select u.id userId,u.name,s.stu_id stuId,s.school
--     from student s
--     join user u on u.id=s.user_id
--     where u.role=0
--     and u.status<>2
--     and u.deleted_at is null
--     and (#{unassigned}=0 or s.group_id is null)
--     and concat(u.name,s.stu_id,s.school) like concat('%',#{keyword},'%')
--     order by u.id

-- TeamMapper.searchTeachers · 查询
-- -- 检索可选教师
-- select u.id userId,u.name,t.teacher_id teacherId,t.school
--     from teacher t
--     join user u on u.id=t.user_id
--     where role=1
--     and status=0
--     and deleted_at is null
--     and concat(u.name,t.teacher_id) like concat('%',#{keyword},'%')
--     order by u.id

-- TeamMapper.insertTeam · 插入
-- -- 创建团队并设置队长
-- insert into `group`(name,captain_id) values(#{name},#{captainId})

-- TeamMapper.renameTeam · 更新
-- -- 队长修改团队名
-- update `group` set name=#{name} where id=#{groupId} and captain_id=#{captainId} and deleted_at is null

-- TeamMapper.teams · 查询
-- -- 查询团队列表或详情及人数
-- select g.id,g.name,g.captain_id captainId,g.capacity,u.nkname captain,1+(select count(*) from membership m where m.group_id=g.id and left_at is null) memberCount
-- from `group` g join user u on u.id=g.captain_id where g.deleted_at is null and g.name like concat('%',#{keyword},'%') order by g.id

-- TeamMapper.countEligibleTeachers · 查询
-- -- 检查新队长是否为有效教师
-- select count(*) from teacher t join user u on u.id=t.user_id
--     where t.user_id=#{teacherId}
--     and u.role=1
--     and status=0
--     and deleted_at is null

-- TeamMapper.transferCaptain · 更新
-- -- 转让队长
-- update `group` set captain_id=#{teacherId} where id=#{groupId}

-- TeamMapper.memberIds · 查询
-- -- 查询全体在队学生
-- select user_id from student where group_id=#{groupId} order by user_id

-- TeamMapper.closeTeamApplications · 更新
-- -- 解散时关闭团队待审申请
-- update group_apply set state='CLOSED' where group_id=#{groupId} and state='PENDING'

-- TeamMapper.deleteTeamDrafts · 更新
-- -- 逻辑删除团队比赛草稿
-- update contest set deleted_at=now(3) where group_id=#{groupId} and state='DRAFT'

-- TeamMapper.deleteTeam · 更新
-- -- 逻辑删除团队
-- update `group` set deleted_at=now(3) where id=#{groupId}

-- ===== 09 备查 | 系统初始化 =====
-- 首次启动检查管理员。启用示例且题库为空时才写入样题。
-- 重复启动会重复添加数据吗？ 初始化分支会检查现有管理员与题目数量，常规启动跳过已完成的初始化。

-- AccountMapper.countAdmins · 查询
-- -- 检查现有管理员，决定是否初始化
-- select count(*) from admin a join user u on a.user_id=u.id where u.role=2 and u.deleted_at is null

-- AccountMapper.countProblems · 查询
-- -- 检查题库是否为空
-- select count(*) from problem

-- AccountMapper.insertSample · 插入
-- -- 写入启动样题
-- insert into problem(creator,title,desc_path,is_public,difficulty)
--     values(#{userId},#{title},#{descriptionKey},1,1)
