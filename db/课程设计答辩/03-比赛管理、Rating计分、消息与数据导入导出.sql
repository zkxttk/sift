-- SIFT 课程设计答辩 比赛管理 · Rating 计分 · 消息 · 数据导入导出
-- 10 组功能 · 66 项 Mapper SQL（含公共片段）· 10 个视图 · 9 个存储过程 · 3 个触发器
-- 选择已初始化的 MySQL 8 测试库后执行。只有第一部分的 SELECT 和 WITH 查询会执行。
-- 第二部分为按优先级编排的源码，逐行注释，包含参数、动态标签与数据库对象定义。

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

-- 第二部分　业务 SQL 及数据库对象源码

-- ===== 01 必讲 | 排行榜、首次通过与罚时 =====
-- 先过滤有效赛中提交，找每题首次通过，再统计此前的失败次数。按用户汇总解题数与罚时，最后用 RANK() 分配并列名次。
-- 同一秒内的提交怎么区分先后？ 先比较 submit_time，时间相同时用提交 ID 打破平局。首次通过后再提交不增加该题罚时。解题数降序、罚时升序，完全相同的成绩并列。

-- ScoringMapper.board · 查询
-- -- 查询实时排名与昵称
-- select v.user_id userId,u.nkname nickname,v.solved,v.penalty,v.position_no as `rank`
-- from v_contest_rank v join user u on u.id=v.user_id where v.contest_id=#{cid} order by v.solved desc,v.penalty,v.user_id

-- ScoringMapper.listCells · 查询
-- -- 生成选手各题成绩明细
-- select r.user_id userId,cp.id seq,cp.problem_id problemId,cp.title,
--   (select count(*) from v_valid v where v.contest_id=r.contest_id
--     and v.user_id=r.user_id
--     and v.problem_id=cp.problem_id
--     and (f.id is null or (v.submit_time,v.id)<=(f.submit_time,f.id))) attempts,
--   f.id is not null passed,timestampdiff(minute,c.contest_begin_time,f.submit_time) firstMinute,
--   f.id=(select ff.id from v_first ff where ff.contest_id=c.id
--     and ff.problem_id=cp.problem_id
--     order by ff.submit_time,ff.id limit 1) firstBlood
--   from register r join contest c on c.id=r.contest_id join contest_problem cp on cp.contest_id=r.contest_id
--   left join v_first f on f.contest_id=r.contest_id and f.user_id=r.user_id and f.problem_id=cp.problem_id
--   where c.id=#{contestId} and r.state='APPROVED' order by r.user_id,cp.id

-- ScoringMapper.boardMetadata · 查询
-- -- 获取榜单版本、截止时间和结算标记
-- select final_version finalVersion,if(#{frozen},timestampadd(minute,-frozen_time,contest_end_time),now(3)) asOf,finalized_at is null provisional
--     from contest
--     where id=#{contestId}

-- 视图 · v_valid
-- -- 过滤正式比赛的有效提交
-- CREATE VIEW v_valid AS
--  SELECT s.* FROM submit s JOIN `register` r ON r.user_id=s.user_id AND r.contest_id=s.contest_id
--  JOIN contest c ON c.id=s.contest_id
--  WHERE s.kind='CONTEST' AND s.eligible=1 AND r.state='APPROVED'
--  AND c.state IN ('PUBLISHED','ARCHIVED') AND s.submit_time>=c.contest_begin_time
--  AND s.submit_time<c.contest_end_time AND s.status BETWEEN 0 AND 5;

-- 视图 · v_first
-- -- 反连接排除同题已有更早通过记录的提交，时间相同则比较 ID。
-- CREATE VIEW v_first AS
--  SELECT a.contest_id,a.user_id,a.problem_id,a.submit_time,a.id
--  FROM v_valid a LEFT JOIN v_valid b ON b.contest_id=a.contest_id AND b.user_id=a.user_id
--  AND b.problem_id=a.problem_id AND b.status=0 AND (b.submit_time<a.submit_time
--  OR (b.submit_time=a.submit_time AND b.id<a.id))
--  WHERE a.status=0 AND b.id IS NULL;

-- 视图 · v_penalty
-- -- 加罚只数首次通过前的状态 1～5，每次加 20 分钟。
-- CREATE VIEW v_penalty AS
--  SELECT f.contest_id,f.user_id,f.problem_id,
--  TIMESTAMPDIFF(MINUTE,c.contest_begin_time,f.submit_time)+20*COUNT(w.id) AS minutes_used
--  FROM v_first f JOIN contest c ON c.id=f.contest_id
--  LEFT JOIN v_valid w ON w.contest_id=f.contest_id AND w.user_id=f.user_id
--  AND w.problem_id=f.problem_id AND w.status BETWEEN 1 AND 5
--  AND (w.submit_time<f.submit_time OR (w.submit_time=f.submit_time AND w.id<f.id))
--  GROUP BY f.contest_id,f.user_id,f.problem_id,c.contest_begin_time,f.submit_time;

-- 视图 · v_live_rank
-- -- 每位选手的通过数和总罚时
-- CREATE VIEW v_live_rank AS
--  SELECT r.contest_id,r.user_id,COUNT(p.problem_id) solved,COALESCE(SUM(p.minutes_used),0) penalty
--  FROM `register` r LEFT JOIN v_penalty p ON p.contest_id=r.contest_id AND p.user_id=r.user_id
--  JOIN contest c ON c.id=r.contest_id
--  WHERE r.state='APPROVED' AND c.state IN ('PUBLISHED','ARCHIVED')
--  GROUP BY r.contest_id,r.user_id;

-- 视图 · v_contest_rank
-- -- 窗口按比赛分区，排名仅使用解题数和罚时，不能把用户 ID 放进排名条件。
-- CREATE OR REPLACE VIEW v_contest_rank AS
-- SELECT v.*, RANK() OVER(PARTITION BY contest_id ORDER BY solved DESC,penalty) position_no FROM v_live_rank v;

-- ===== 02 必讲 | Rating 结算与重复结算保护 =====
-- 锁定比赛并检查是否满足结算条件。Java 筛选计分选手、计算增量，存储过程按用户 ID 顺序锁定成绩，更新学生积分、报名结果、结算版本和消息。
-- 重测后再结算会重复加分吗？ 同一版本不能再次提交。重新结算时，当前积分加上新增量再减去旧增量，并保证积分不低于 0。例如 1000 已加 50 成为 1050，新结果为加 30，只需扣回 20，最终为 1030。

-- ScoringMapper.captureRatings · 更新
-- -- 仅首次结算前补齐赛前积分
-- update register r join contest c on c.id=r.contest_id
--     join student s on s.user_id=r.user_id
--     join user u on u.id=s.user_id
--     set r.rating_before=s.rating
--     where c.state='PUBLISHED'
--     and c.contest_begin_time<=now(3)
--     and r.state in ('APPROVED','INVALID')
--     and u.role=0
--     and r.rating_before is null
--     and c.final_version=0

-- ScoringMapper.pendingContests · 查询
-- -- 查找待封榜或待结算比赛
-- select id from contest c where (c.state='PUBLISHED' and now(3)>=timestampadd(minute,-c.frozen_time,c.contest_end_time)
--     and now(3)<c.contest_end_time
--     and frozen_board is null) or (state in ('PUBLISHED','ARCHIVED')
--     and contest_end_time<=now(3)
--     and finalized_at is null)
--     order by contest_end_time,id

-- ScoringMapper.lockSettlement · 查询
-- -- 锁定比赛并检查结算条件
-- select is_rated,rating_limit,final_version,group_id,finalized_at is null
--     and contest_end_time<=now(3)
--     and state in ('PUBLISHED','ARCHIVED') ready
--     from contest
--     where id=#{contestId} for update

-- ScoringMapper.countUnfinished · 查询
-- -- 检查是否仍有未完成的有效提交
-- select count(*) from submit s join register r on s.user_id=r.user_id
--     and s.contest_id=r.contest_id
--     where s.contest_id=#{contestId}
--     and s.kind='CONTEST'
--     and s.eligible=1
--     and r.state='APPROVED'
--     and s.status>=6

-- ScoringMapper.listResults · 查询
-- -- 读取排名、赛前分、旧积分变化和有效提交情况
-- select r.user_id uid,r.state,r.rating_before rating,r.rating_deta oldDelta,v.solved,v.penalty,
--   exists(select 1 from v_valid x where x.contest_id=r.contest_id and x.user_id=r.user_id) submitted,
--   rank() over(order by v.solved desc,v.penalty) positionNo
--   from register r left join v_live_rank v on v.user_id=r.user_id and v.contest_id=r.contest_id
--   where r.contest_id=#{contestId} and r.state in ('APPROVED','INVALID') order by r.user_id

-- ScoringMapper.finalizeContest · 过程调用
-- -- 按新旧积分差额结算并通知
-- CALL sp_finalize_contest(#{cid}, #{version}, #{results})

-- 存储过程 · sp_finalize_contest
-- -- 先用 final_version 防止重复结算，再按选手处理积分差额。写入和通知共用外层事务。
-- CREATE PROCEDURE sp_finalize_contest(p_cid INT,p_version INT,p_rows JSON)
-- BEGIN
--   DECLARE current_rating,old_delta,actual_delta INT;
--   IF EXISTS(SELECT 1 FROM submit s JOIN register r ON r.user_id=s.user_id AND r.contest_id=s.contest_id
--       WHERE s.contest_id=p_cid AND s.kind='CONTEST' AND s.eligible=1 AND r.state='APPROVED' AND s.status>=6) THEN
--     SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='仍有未完成的评测';
--   END IF;
--   UPDATE contest SET final_version=p_version,finalized_at=NOW(3),makeup_open=(group_id IS NOT NULL)
--     WHERE id=p_cid AND final_version=p_version-1 AND finalized_at IS NULL
--       AND state IN ('PUBLISHED','ARCHIVED') AND contest_end_time<=NOW(3);
--   IF ROW_COUNT()<>1 THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='比赛结算版本失效'; END IF;
--   BEGIN
--     DECLARE done BOOLEAN DEFAULT FALSE;
--     DECLARE uid,delta,position_no,solved_num,minutes_used INT;
--     DECLARE why VARCHAR(24);
--     DECLARE results_cursor CURSOR FOR
--       SELECT t.* FROM JSON_TABLE(p_rows,'$[*]' COLUMNS(
--         participant INT PATH '$.uid',change_by INT PATH '$.delta' DEFAULT '0' ON EMPTY,
--         reason VARCHAR(24) PATH '$.reason',ranking INT PATH '$.positionNo',
--         solved INT PATH '$.solved',penalty INT PATH '$.penalty')) t ORDER BY t.participant;
--     DECLARE CONTINUE HANDLER FOR NOT FOUND SET done=TRUE;
--     OPEN results_cursor;
--     apply_scores: LOOP
--       FETCH results_cursor INTO uid,delta,why,position_no,solved_num,minutes_used;
--       IF done THEN LEAVE apply_scores; END IF;
--       SELECT COALESCE(rating_deta,0) INTO old_delta FROM register WHERE contest_id=p_cid AND user_id=uid FOR UPDATE;
--       IF done THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='报名记录缺失'; END IF;
--       SET actual_delta=COALESCE(delta,0);
--       IF actual_delta<>old_delta THEN
--         SELECT rating INTO current_rating FROM student WHERE user_id=uid FOR UPDATE;
--         IF done THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='积分记录缺失'; END IF;
--         SET actual_delta=GREATEST(old_delta-current_rating,actual_delta);
--         UPDATE student SET rating=current_rating+actual_delta-old_delta WHERE user_id=uid;
--       END IF;
--       UPDATE register SET rating_deta=actual_delta,rating_reason=why,final_rank=position_no,
--         solved=solved_num,penalty=minutes_used WHERE contest_id=p_cid AND user_id=uid;
--       INSERT INTO message(reciver,kind,event_key,content,target_id)
--         VALUES(uid,'RESULT',CONCAT(p_cid,'-',p_version),CONCAT('比赛 #',p_cid,' 已结算，评分变化 ',actual_delta),p_cid)
--         ON DUPLICATE KEY UPDATE id=message.id;
--     END LOOP;
--     CLOSE results_cursor;
--   END;
-- END$$

-- ===== 03 必讲 | 比赛发布、报名与资格变更 =====
-- 发布过程验证草稿归属、报名截止时间、赛题、隐藏测试点与语言。公开赛等符合条件的报名可自动批准，私有赛受团队关系与邀请状态影响。
-- 取消资格为什么影响已计算的榜单？ v_valid 要求报名状态为 APPROVED。管理员把报名改为 INVALID 后，有效成绩范围改变，旧结算时间清空，后续重新计算积分。

-- ContestMapper.lockTeam · 查询
-- -- 锁定所属团队
-- select id from `group` where id=#{groupId} for update

-- ContestMapper.publish · 过程调用
-- -- 核对题目、语言与报名截止时间后发布
-- CALL sp_publish_contest(#{cid}, #{actor})

-- ContestMapper.lockMembership · 查询
-- -- 锁定报名者的有效入队记录
-- select id from membership where active_user=#{userId} and group_id=#{groupId} for update

-- ContestMapper.saveRegistration · 插入
-- -- 写入报名或更新原报名状态
-- insert into register(user_id,contest_id,membership_id,state)
--     values(#{userId},#{contestId},#{membershipId},#{state})
--     on duplicate key update membership_id=#{membershipId},state=#{state}

-- ContestMapper.invite · 插入
-- -- 批量邀请团队在队成员
-- insert into register(user_id,contest_id,membership_id,state) select user_id,#{contestId},id,'INVITED'
--     from membership
--     where active_user=#{userId}
--     and group_id=#{groupId}
--     and not exists(select 1
--     from register
--     where user_id=#{userId}
--     and contest_id=#{contestId})

-- ContestMapper.lockRegistration · 查询
-- -- 锁定一条报名记录
-- select state from register where contest_id=#{contestId} and user_id=#{userId} for update

-- ContestMapper.reviewRegistration · 过程调用
-- -- 审核参赛资格，管理员变更使结算失效
-- CALL sp_review_registration(#{state}, #{reason}, #{cid}, #{uid}, #{admin})

-- ContestMapper.listRegistrations · 查询
-- -- 查询报名名单和审核状态
-- select r.user_id userId,u.nkname nickname,r.state
--     from register r
--     join user u on r.user_id=u.id
--     where r.contest_id=#{contestId}
--     order by r.user_id

-- 存储过程 · sp_publish_contest
-- -- 核对题目、语言与报名截止时间后发布
-- CREATE PROCEDURE sp_publish_contest(p_cid INT,p_actor INT)
-- BEGIN
--   DECLARE available_count INT;
--   SELECT COUNT(*) INTO available_count FROM contest_problem cp JOIN problem p ON p.id=cp.problem_id
--     WHERE cp.contest_id=p_cid AND p.deleted_at IS NULL AND (p.is_public=1 OR p.creator=p_actor)
--       AND EXISTS(SELECT 1 FROM test_case t WHERE t.problem_id=p.id AND t.is_sample=0) FOR UPDATE;
--   UPDATE contest SET state='PUBLISHED'
--     WHERE id=p_cid AND creator=p_actor AND state='DRAFT' AND deleted_at IS NULL AND NOW(3)<register_end_time
--       AND available_count>0 AND available_count=(SELECT COUNT(*) FROM contest_problem WHERE contest_id=p_cid)
--       AND EXISTS(SELECT 1 FROM contest_lang WHERE contest_id=p_cid);
--   SELECT ROW_COUNT() AS published;
-- END$$

-- 存储过程 · sp_review_registration
-- -- 审核参赛资格，管理员变更使结算失效
-- CREATE PROCEDURE sp_review_registration(p_state VARCHAR(16),p_reason VARCHAR(200),p_cid INT,p_uid INT,p_admin BOOLEAN)
-- BEGIN
--   IF p_admin THEN UPDATE contest SET finalized_at=NULL WHERE id=p_cid; END IF;
--   UPDATE register SET state=p_state,invalid_reason=IF(p_state='INVALID',p_reason,NULL)
--     WHERE contest_id=p_cid AND user_id=p_uid AND
--       ((p_admin AND ((state='APPROVED' AND p_state='INVALID') OR (state='INVALID' AND p_state='APPROVED')))
--        OR (NOT p_admin AND state='PENDING' AND p_state IN ('APPROVED','REJECTED')));
--   SELECT ROW_COUNT() AS reviewed;
-- END$$

-- 视图 · v_contest_detail
-- -- 动态比赛阶段
-- CREATE OR REPLACE VIEW v_contest_detail AS
-- SELECT c.id,c.creator creatorId,c.title,c.group_id groupId,IF(c.is_public,'PUBLIC','PRIVATE') visibility,
--  c.frozen_time frozenTime,c.register_begin_time registerBeginTime,c.register_end_time registerEndTime,
--  c.contest_begin_time contestBeginTime,c.contest_end_time contestEndTime,c.is_rated isRated,
--  c.rating_limit ratingLimit,c.makeup_open makeupOpen,c.state,c.final_version finalVersion,c.finalized_at finalizedAt,
--  CASE WHEN c.state<>'PUBLISHED' THEN c.state WHEN NOW(3)<c.register_begin_time THEN 'UPCOMING'
--       WHEN NOW(3)<c.register_end_time THEN 'REGISTERING' WHEN NOW(3)<c.contest_begin_time THEN 'WAITING'
--       WHEN NOW(3)<c.contest_end_time THEN 'RUNNING' ELSE 'ENDED' END phase
-- FROM contest c WHERE c.deleted_at IS NULL;

-- ===== 04 重点 | 封榜快照与题目统计 =====
-- 进入封榜时段后锁定比赛并保存 JSON 快照。普通用户看快照，管理员能看实时榜。更新全站题目与赛题统计时采用不同口径。
-- 为什么一道题的尝试数和提交次数不相等？ 全站 problem 统计提交次数，contest_problem 按参赛者去重。同一人尝试五次，赛题尝试人数只增加一人。

-- ScoringMapper.lockFreezeState · 查询
-- -- 锁定并判断是否需要封榜快照
-- select (c.state='PUBLISHED' and now(3)>=timestampadd(minute,-c.frozen_time,c.contest_end_time)
--     and now(3)<c.contest_end_time)
--     and frozen_board is null needed
--     from contest c
--     where id=#{contestId} for update

-- ScoringMapper.saveSnapshot · 更新
-- -- 写入封榜 JSON
-- update contest set frozen_board=#{snapshot} where id=#{contestId}

-- ScoringMapper.frozenBoard · 查询
-- -- 封榜时读取已有快照
-- select cast(frozen_board as char) snapshot
--     from contest c
--     where c.id=#{contestId}
--     and c.state='PUBLISHED' and now(3)>=timestampadd(minute,-c.frozen_time,c.contest_end_time)
--     and now(3)<c.contest_end_time

-- ScoringMapper.problemIds · 查询
-- -- 查询需要刷新统计的赛题
-- select problem_id from contest_problem where contest_id=#{contestId} order by problem_id

-- ScoringMapper.refreshStats · 过程调用
-- -- 刷新题目次数和比赛尝试人数
-- CALL sp_refresh_problem_stats(#{pid}, #{cid})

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

-- 视图 · v_problem_people
-- -- 按题目去重统计尝试和通过人数
-- CREATE VIEW v_problem_people AS
--  SELECT contest_id,problem_id,COUNT(DISTINCT user_id) tried,
--  COUNT(DISTINCT IF(status=0,user_id,NULL)) passed FROM v_valid GROUP BY contest_id,problem_id;

-- 视图 · v_effective_submission
-- -- 有效练习、比赛和补题提交
-- CREATE OR REPLACE VIEW v_effective_submission AS
-- SELECT s.id,s.user_id,s.problem_id,s.contest_id,s.submit_time,s.lang,s.status,s.kind,s.membership_id
-- FROM submit s WHERE s.eligible=1 AND s.status BETWEEN 0 AND 5
--  AND (s.contest_id IS NULL OR EXISTS (
--    SELECT 1 FROM register r JOIN contest c ON c.id=r.contest_id
--    WHERE r.user_id=s.user_id AND r.contest_id=s.contest_id AND r.state='APPROVED'
--      AND c.state IN ('PUBLISHED','ARCHIVED')));

-- ===== 05 重点 | 设置计分、提前结束、取消与归档 =====
-- 管理员设置计分开关和上限。提前结束时调整封榜时长。首次切换到 CANCELLED 自动发消息，归档和开放补题各有权限条件。
-- 比赛设置计分是否意味着所有人都会加减分？ 还要考虑身份、资格、赛前积分上限、有效提交和计分人数。只有一名符合条件的选手时标为 TOO_FEW。

-- ContestMapper.updateRating · 更新
-- -- 启用或取消计分，记录管理员与时间
-- update contest set is_rated=#{rated},rating_limit=#{ratingLimit},rated_by=#{adminId},rated_at=if(#{rated},now(3),null)
--     where id=#{contestId}

-- ContestMapper.endEarly · 更新
-- -- 提前结束比赛，修正封榜时长
-- update contest set frozen_time=least(frozen_time,timestampdiff(minute,contest_begin_time,now(3))),contest_end_time=now(3)
--     where id=#{contestId}

-- ContestMapper.cancel · 更新
-- -- 取消比赛并关闭补题
-- update contest set state='CANCELLED',makeup_open=0 where id=#{contestId}

-- ContestMapper.archive · 更新
-- -- 归档比赛
-- update contest set state='ARCHIVED' where id=#{contestId}

-- ContestMapper.openMakeup · 更新
-- -- 开放团队补题
-- update contest set makeup_open=1 where id=#{contestId}

-- ContestMapper.ratingHistory · 查询
-- -- 查看个人已结算积分记录
-- select r.contest_id contestId,c.title,r.rating_before ratingBefore,r.rating_deta ratingDelta,r.rating_reason ratingReason,r.final_rank finalRank,c.final_version finalVersion
--     from register r
--     join contest c on c.id=r.contest_id
--     where r.user_id=#{userId}
--     and c.finalized_at is not null
--     order by c.contest_end_time desc

-- 触发器 · trg_contest_cancel
-- -- 只在第一次切换到取消状态时通知，消息事件键还能防止同一事件重复插入。
-- CREATE TRIGGER trg_contest_cancel AFTER UPDATE ON contest FOR EACH ROW
-- BEGIN
--   IF OLD.state<>'CANCELLED' AND NEW.state='CANCELLED' THEN
--     INSERT INTO message(reciver,content,kind,event_key,target_id)
--       SELECT user_id,'比赛已取消','REGISTRATION',CONCAT('cancel',contest_id),contest_id
--       FROM register WHERE contest_id=NEW.id ON DUPLICATE KEY UPDATE id=message.id;
--   END IF;
-- END$$

-- ===== 06 重点 | 公告、提醒、通知与已读状态 =====
-- 公告按请求键向用户分发。定时任务可能多次扫描同一场比赛，消息表通过接收人、类型和事件键唯一约束去重。已读时间与逻辑删除时间独立。
-- 定时任务重复执行为什么不会反复提醒？ 同一接收人、同一类型和同一事件键命中唯一索引，重复分支不再插入新记录。公告重试按事件键统计原有接收人数。

-- InboxMapper.sendAnnouncement · 过程调用
-- -- 按请求键发布公告并返回接收人数
-- CALL sp_send_announcement(#{sender}, #{content}, #{event})

-- InboxMapper.insertReminders · 插入
-- -- 给已通过报名的用户发送赛前半小时提醒
-- insert into message(reciver,kind,event_key,content,target_id) select r.user_id,'REMINDER',concat(c.id,'-',c.contest_begin_time),concat('即将开赛 · ',c.title),c.id
--     from contest c
--     join register r on r.contest_id=c.id
--     where r.state='APPROVED'
--     and c.state='PUBLISHED'
--     and now(3)>=c.contest_begin_time-interval 30 minute
--     and now(3)<c.contest_begin_time
--     on duplicate key update content=message.content

-- InboxMapper.messageView · 公共片段，拼接后使用
-- -- 公共消息字段
-- select id,kind,content,target_id targetId,recive_time receivedAt,read_at readAt
--     from message
--     where reciver=#{userId}
--     and deleted_at is null

-- InboxMapper.listMessages · 查询
-- -- 筛选用户消息
-- select id,kind,content,target_id targetId,recive_time receivedAt,read_at readAt
--     from message
--     where reciver=#{userId}
--     and deleted_at is nulland (#{kind} is null or kind=#{kind})
--     and (#{unread}=0 or read_at is null)
--     order by id desc

-- InboxMapper.findMessage · 查询
-- -- 读取消息详情
-- select id,kind,content,target_id targetId,recive_time receivedAt,read_at readAt
--     from message
--     where reciver=#{userId}
--     and deleted_at is nulland id=#{messageId}

-- InboxMapper.countUnread · 查询
-- -- 统计未读数
-- select count(*) from message where reciver=#{userId} and deleted_at is null and read_at is null

-- InboxMapper.markRead · 更新
-- -- 标记单条已读
-- update message set read_at=coalesce(read_at,now(3))
--     where reciver=#{userId}
--     and id=#{messageId}
--     and deleted_at is null

-- InboxMapper.markAllRead · 更新
-- -- 全部标为已读
-- update message set read_at=now(3) where reciver=#{userId} and read_at is null and deleted_at is null

-- InboxMapper.deleteMessage · 更新
-- -- 逻辑删除消息
-- update message set deleted_at=now(3) where reciver=#{userId} and id=#{messageId} and deleted_at is null

-- InboxMapper.latestMessageId · 查询
-- -- 获取最新消息 ID 用于推送
-- select coalesce(max(id),0) from message where reciver=#{userId}

-- 存储过程 · sp_send_announcement
-- -- 按请求键发布公告并返回接收人数
-- CREATE PROCEDURE sp_send_announcement(p_sender INT,p_content VARCHAR(200),p_event VARCHAR(96))
-- BEGIN
--   IF NOT EXISTS(SELECT 1 FROM user WHERE id=p_sender AND role=2 AND deleted_at IS NULL) THEN
--     SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='仅管理员可发布公告';
--   END IF;
--   INSERT INTO message(reciver,kind,sender,content,event_key)
--     SELECT id,'ANNOUNCEMENT',p_sender,p_content,p_event FROM user WHERE deleted_at IS NULL
--     ON DUPLICATE KEY UPDATE id=message.id;
--   SELECT COUNT(*) AS recipients FROM message WHERE kind='ANNOUNCEMENT' AND event_key=p_event;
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

-- ===== 07 备查 | 批量导入题目、学生和导出成绩 =====
-- Java 解析 ZIP 或 Excel 并校验文件。导入题目先保存私有题和测试点，再验证隐藏点并设置公开状态。学生导入复用账号创建过程。
-- 一条导入失败会影响其他记录吗？ 按记录划分事务，失败的记录回滚并写入错误报告，其他记录可继续。题面、源码和测试内容由文件系统管理。

-- ExchangeMapper.findTag · 查询
-- -- 按名称查找已有标签
-- select id from algorithm where title=#{title}

-- ExchangeMapper.countDuplicateProblems · 查询
-- -- 检查导入题目重名
-- select count(*) from problem where creator=#{creatorId} and title=#{title} and deleted_at is null

-- ExchangeMapper.finishImport · 过程调用
-- -- 检查导入题目的隐藏点并设置可见性
-- CALL sp_import_problem(#{pid}, #{creator}, #{published})

-- ExchangeMapper.exportProblem · 查询
-- -- 获取导出题目资料
-- select title,desc_path,difficulty,time_ms,memory_mb,is_public
--     from v_problem_export
--     where id=#{problemId}
--     and (is_public=1 or creator=#{userId})

-- ExchangeMapper.listTags · 查询
-- -- 读取题目的标签名称
-- select a.title from label l join algorithm a on a.id=l.algorithm_id
--     where l.problem_id=#{problemId}
--     order by a.id

-- ExchangeMapper.listCases · 查询
-- -- 按权限导出样例或全部测试点
-- select * from test_case where problem_id=#{problemId} and (is_sample=1 or #{includeCases}=1) order by seq

-- ExchangeMapper.exportRating · 查询
-- -- 导出参赛学生学号及积分变化
-- select s.stu_id,r.rating_deta from register r
--     left join student s on r.user_id=s.user_id
--     where r.user_id=#{userId}
--     and r.contest_id=#{contestId}

-- 存储过程 · sp_import_problem
-- -- 检查导入题目的隐藏点并设置可见性
-- CREATE PROCEDURE sp_import_problem(p_id INT,p_creator INT,p_public BOOLEAN)
-- BEGIN
--   IF NOT EXISTS(SELECT 1 FROM problem WHERE id=p_id AND creator=p_creator AND deleted_at IS NULL FOR UPDATE)
--     OR NOT EXISTS(SELECT 1 FROM test_case WHERE problem_id=p_id AND is_sample=0) THEN
--     SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='导入题目缺少隐藏测试点';
--   END IF;
--   UPDATE problem SET is_public=p_public WHERE id=p_id;
-- END$$

-- 视图 · v_problem_export
-- -- 可导出的题面及标签
-- CREATE OR REPLACE VIEW v_problem_export AS
-- SELECT id,title,creator,desc_path,difficulty,time_ms,memory_mb,is_public,
--  (SELECT JSON_ARRAYAGG(a.title) FROM label l JOIN algorithm a ON a.id=l.algorithm_id
--   WHERE l.problem_id=p.id) tag_names
-- FROM problem p WHERE deleted_at IS NULL;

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

-- ===== 08 备查 | 创建草稿与编排赛题 =====
-- 比赛和题目通过 contest_problem 关联，赛内题序与题库 ID 分开。编辑草稿时在事务内替换赛题和语言。
-- 同一道题可以用于不同比赛吗？ 可以。主键限制同一场比赛不重复选择该题，另一组唯一约束保证场内题号不重复。

-- ContestMapper.insertContest · 插入
-- -- 建立比赛草稿
-- insert into contest set title=#{title},creator=#{creatorId},desc_path=#{descriptionKey},group_id=#{groupId},is_public=#{published},frozen_time=#{frozenTime},register_begin_time=#{registerBegin},register_end_time=#{registerEnd},contest_begin_time=#{contestBegin},contest_end_time=#{contestEnd}

-- ContestMapper.updateContest · 更新
-- -- 更新比赛配置
-- update contest set title=#{title},creator=#{creatorId},desc_path=#{descriptionKey},group_id=#{groupId},is_public=#{published},frozen_time=#{frozenTime},register_begin_time=#{registerBegin},register_end_time=#{registerEnd},contest_begin_time=#{contestBegin},contest_end_time=#{contestEnd}
--     where id=#{contestId}

-- ContestMapper.clearEntries · 删除
-- -- 重建赛题前清除旧关联
-- delete from contest_problem where contest_id=#{contestId}

-- ContestMapper.clearLanguages · 删除
-- -- 重建语言配置前清除旧配置
-- delete from contest_lang where contest_id=#{contestId}

-- ContestMapper.insertLanguage · 插入
-- -- 增加允许语言
-- insert into contest_lang values(#{contestId},#{language})

-- ContestMapper.findAvailableProblem · 查询
-- -- 检查候选赛题
-- select title from problem where id=#{problemId}
--     and deleted_at is null
--     and (creator=#{creatorId} or is_public=1)

-- ContestMapper.insertEntry · 插入
-- -- 添加赛题、题号和赛内标题
-- insert into contest_problem(contest_id,id,problem_id,title)
--     values(#{contestId},#{seq},#{problemId},#{title})

-- ContestMapper.deleteDraft · 更新
-- -- 逻辑删除比赛草稿
-- update contest set deleted_at=now(3) where id=#{contestId}

-- ===== 09 备查 | 比赛列表、详情与题面 =====
-- 视图计算动态阶段，调用方再关联当前用户的报名记录和已批准人数。题面文件通过路径读取。
-- 为什么不能在视图里直接写当前学生 ID？ 普通视图没有请求参数。当前会话身份由 Java 提供，在外层 SQL 绑定 userId，才能区分每个人的 myState。

-- ContestMapper.contestView · 公共片段，拼接后使用
-- -- 组合比赛信息、当前阶段和本人报名状态
-- select c.*,(select count(*) from register where contest_id=c.id and state='APPROVED') registered,
--     r.state myState,r.rating_reason ratingReason
--   from v_contest_detail c left join register r on r.contest_id=c.id and r.user_id=#{userId}
--   where 1=1

-- ContestMapper.findContest · 动态 SQL，保留 MyBatis 标签
-- <!-- 查询一场比赛，可加锁 -->
-- select c.*,(select count(*) from register where contest_id=c.id and state='APPROVED') registered,
--     r.state myState,r.rating_reason ratingReason
--   from v_contest_detail c left join register r on r.contest_id=c.id and r.user_id=#{userId}
--   where 1=1 and c.id=#{contestId}<if test="lock"> FOR UPDATE</if>

-- ContestMapper.listContests · 查询
-- -- 查询未删除比赛及阶段
-- select c.*,(select count(*) from register where contest_id=c.id and state='APPROVED') registered,
--     r.state myState,r.rating_reason ratingReason
--   from v_contest_detail c left join register r on r.contest_id=c.id and r.user_id=#{userId}
--   where 1=1 order by c.contestBeginTime desc,c.id desc

-- ContestMapper.findDescription · 查询
-- -- 获取比赛描述文件路径
-- select desc_path from contest where id=#{contestId}

-- ContestMapper.listLanguages · 查询
-- -- 查看允许使用的语言
-- select lang from contest_lang where contest_id=#{contestId} order by lang

-- ContestMapper.listEntries · 查询
-- -- 按题号读取赛题
-- select id seq,problem_id problemId,title from contest_problem where contest_id=#{contestId} order by id

-- ContestMapper.problemTitle · 查询
-- -- 查看比赛内题名
-- select title from contest_problem where contest_id=#{contestId} and problem_id=#{problemId}

-- ===== 10 备查 | 评测监控与队列暂停 =====
-- 队列汇总统计等待与运行任务，监控视图查看节点心跳。管理员更新 queue_control，领取过程读取该行，Java 另外记录审计。
-- 暂停后正在运行的任务会被杀掉吗？ 暂停只阻止领取新任务，正在运行的任务可以继续完成，用户仍可提交。恢复后继续消费排队任务。

-- InboxMapper.queueSummary · 查询
-- -- 汇总排队数、运行数和平均等待时间
-- select count(if(status=6,1,null)) pending,count(if(status=7,1,null)) running,avg(timestampdiff(microsecond,queued_at,started_at)/1000) averageWaitMs
--     from judge_job

-- InboxMapper.countRecentSubmissions · 查询
-- -- 统计最近 5 分钟提交量
-- select count(*) from submit where submit_time>now(3)-interval 5 minute

-- InboxMapper.listNodes · 查询
-- -- 查看评测节点和心跳
-- select node_name nodeName,heartbeat_at heartbeatAt from v_judge_monitor

-- InboxMapper.queuePaused · 查询
-- -- 读取队列暂停开关
-- select paused+0 from queue_control where id=1

-- InboxMapper.recentFailures · 查询
-- -- 查询最近 100 条系统错误任务
-- select submit_id submitId,version_no versionNo,attempt,diagnostic,finished_at finishedAt
--     from judge_job
--     where status=8
--     order by finished_at desc limit 100

-- InboxMapper.updateQueue · 更新
-- -- 暂停或恢复任务领取
-- update queue_control set paused=#{paused} where id=1

-- 视图 · v_judge_monitor
-- -- 节点心跳、运行数与队列状态
-- CREATE OR REPLACE VIEW v_judge_monitor AS
-- SELECT n.id,n.node_name,n.heartbeat_at,IFNULL(n.heartbeat_at>=NOW(3)-INTERVAL 30 SECOND,0) online,
--  q.paused,COUNT(IF(j.status=7,1,NULL)) running_count,COUNT(IF(j.status BETWEEN 0 AND 5,1,NULL)) finished_count,
--  COUNT(IF(j.status=8,1,NULL)) failed_count
-- FROM judge_node n JOIN queue_control q ON q.id=1 LEFT JOIN judge_job j ON j.node_id=n.id
-- GROUP BY n.id,n.node_name,n.heartbeat_at,q.paused;
