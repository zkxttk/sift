SET NAMES utf8mb4;
-- The caller owns the transaction. Result sets carry IDs and business outcomes.
DELIMITER $$

DROP PROCEDURE IF EXISTS sp_create_user$$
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

-- Password matching happens in Java under the same user row lock.
DROP PROCEDURE IF EXISTS sp_record_login$$
CREATE PROCEDURE sp_record_login(p_uid INT,p_key VARCHAR(32),p_ip VARCHAR(45),p_result VARCHAR(24))
BEGIN
  DECLARE failures INT;
  DECLARE retry_at DATETIME(3);
  IF p_result='SUCCESS' THEN
    UPDATE user SET failed_count=0,locked_until=NULL,last_login_at=NOW(3),last_ip=p_ip WHERE id=p_uid;
  ELSEIF p_uid IS NOT NULL AND p_result='BAD_CREDENTIALS' THEN
    SELECT IF(locked_until IS NULL,failed_count+1,1) INTO failures FROM user WHERE id=p_uid FOR UPDATE;
    IF failures>=3 THEN
      SET retry_at=NOW(3)+INTERVAL 15 MINUTE;
      SET p_result='LOCKED';
    END IF;
    UPDATE user SET failed_count=failures,locked_until=retry_at WHERE id=p_uid;
  END IF;
  INSERT INTO login_log(user_id,identifier,ip,result) VALUES(p_uid,p_key,p_ip,p_result);
  SELECT p_result AS outcome,retry_at AS retryAt;
END$$

DROP PROCEDURE IF EXISTS sp_join_team$$
CREATE PROCEDURE sp_join_team(p_gid INT,p_uid INT,p_actor INT,p_application INT)
BEGIN
  DECLARE mid INT;
  DECLARE owner_id INT;
  DECLARE available INT;
  SELECT s.user_id INTO available FROM student s JOIN user u ON u.id=s.user_id
    WHERE s.user_id=p_uid AND s.group_id IS NULL AND u.status<>2 AND u.role=0 AND u.deleted_at IS NULL FOR UPDATE;
  SELECT captain_id INTO owner_id FROM `group` WHERE id=p_gid AND deleted_at IS NULL FOR UPDATE;
  IF available IS NULL OR NOT (owner_id <=> p_actor) OR owner_id IS NULL
    OR (SELECT COUNT(*) FROM membership WHERE group_id=p_gid AND left_at IS NULL FOR UPDATE)>=399 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='团队或学生不可用';
  END IF;
  INSERT INTO membership(group_id,user_id) VALUES(p_gid,p_uid);
  SET mid=LAST_INSERT_ID();
  UPDATE group_apply SET state='CLOSED',reviewed_at=NOW(3) WHERE user_id=p_uid AND state='PENDING';
  IF p_application IS NULL THEN
    INSERT INTO message(reciver,kind,event_key,content,target_id)
      VALUES(p_uid,'TEAM',CONCAT('join',mid),CONCAT('已加入团队 #',p_gid),p_gid);
  END IF;
END$$

DROP PROCEDURE IF EXISTS sp_review_application$$
CREATE PROCEDURE sp_review_application(p_state VARCHAR(16),p_actor INT,p_aid INT,p_gid INT)
BEGIN
  DECLARE applicant INT;
  SELECT user_id INTO applicant FROM group_apply WHERE id=p_aid AND group_id=p_gid AND state='PENDING' FOR UPDATE;
  IF applicant IS NULL OR p_state NOT IN ('APPROVED','REJECTED')
    OR NOT EXISTS(SELECT 1 FROM `group` WHERE id=p_gid AND captain_id=p_actor AND deleted_at IS NULL FOR UPDATE) THEN
    SELECT 0 AS reviewed;
  ELSE
    UPDATE group_apply SET state=p_state,reviewed_at=NOW(3),reviewer=p_actor WHERE id=p_aid;
    IF p_state='APPROVED' THEN CALL sp_join_team(p_gid,applicant,p_actor,p_aid); END IF;
    SELECT 1 AS reviewed;
  END IF;
END$$

DROP PROCEDURE IF EXISTS sp_save_problem$$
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

DROP PROCEDURE IF EXISTS sp_replace_cases$$
CREATE PROCEDURE sp_replace_cases(p_id INT,p_sample BOOLEAN,p_rows JSON)
BEGIN
  DELETE FROM test_case WHERE problem_id=p_id AND is_sample=p_sample;
  INSERT INTO test_case(problem_id,seq,is_sample,input_path,output_path)
    SELECT p_id,t.seq,p_sample,t.infile_path,t.outfile_path FROM JSON_TABLE(p_rows,'$[*]' COLUMNS(
      seq INT PATH '$.seq',infile_path VARCHAR(100) PATH '$.input',outfile_path VARCHAR(100) PATH '$.output')) t;
END$$

-- Import has already staged the private problem and its files in this transaction.
DROP PROCEDURE IF EXISTS sp_import_problem$$
CREATE PROCEDURE sp_import_problem(p_id INT,p_creator INT,p_public BOOLEAN)
BEGIN
  IF NOT EXISTS(SELECT 1 FROM problem WHERE id=p_id AND creator=p_creator AND deleted_at IS NULL FOR UPDATE)
    OR NOT EXISTS(SELECT 1 FROM test_case WHERE problem_id=p_id AND is_sample=0) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='导入题目缺少隐藏测试点';
  END IF;
  UPDATE problem SET is_public=p_public WHERE id=p_id;
END$$

DROP PROCEDURE IF EXISTS sp_publish_contest$$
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

DROP PROCEDURE IF EXISTS sp_review_registration$$
CREATE PROCEDURE sp_review_registration(p_state VARCHAR(16),p_reason VARCHAR(200),p_cid INT,p_uid INT,p_admin BOOLEAN)
BEGIN
  IF p_admin THEN UPDATE contest SET finalized_at=NULL WHERE id=p_cid; END IF;
  UPDATE register SET state=p_state,invalid_reason=IF(p_state='INVALID',p_reason,NULL)
    WHERE contest_id=p_cid AND user_id=p_uid AND
      ((p_admin AND ((state='APPROVED' AND p_state='INVALID') OR (state='INVALID' AND p_state='APPROVED')))
       OR (NOT p_admin AND state='PENDING' AND p_state IN ('APPROVED','REJECTED')));
  SELECT ROW_COUNT() AS reviewed;
END$$

DROP PROCEDURE IF EXISTS sp_submit_code$$
CREATE PROCEDURE sp_submit_code(p_uid INT,p_pid INT,p_cid INT,p_source VARCHAR(100),p_lang INT,
 p_kind VARCHAR(12),p_mid INT,p_request CHAR(36),p_eligible BOOLEAN)
BEGIN
  -- The caller holds the user lock and compares source content for request replays.
  IF EXISTS(SELECT 1 FROM submit WHERE user_id=p_uid AND submit_time>NOW(3)-INTERVAL 5 SECOND) THEN
    SELECT -1 AS created;
  ELSEIF p_cid IS NOT NULL AND (
    NOT EXISTS(SELECT 1 FROM contest_lang WHERE contest_id=p_cid AND lang=p_lang)
    OR NOT EXISTS(SELECT 1 FROM register WHERE contest_id=p_cid AND user_id=p_uid AND state='APPROVED')) THEN
    SELECT 0 AS created;
  ELSEIF p_kind='MAKEUP' AND NOT EXISTS(SELECT 1 FROM v_makeup WHERE contest_id=p_cid
      AND problem_id=p_pid AND user_id=p_uid AND membership_id=p_mid) THEN
    SELECT 0 AS created;
  ELSEIF p_kind='CONTEST' AND NOT EXISTS(SELECT 1 FROM contest WHERE id=p_cid AND state='PUBLISHED'
            AND NOW(3)>=contest_begin_time AND NOW(3)<contest_end_time FOR UPDATE) THEN
    SELECT 0 AS created;
  ELSE
    INSERT INTO submit(user_id,problem_id,contest_id,submit_code_path,lang,kind,membership_id,request_id,eligible)
      VALUES(p_uid,p_pid,p_cid,p_source,p_lang,p_kind,p_mid,p_request,p_eligible);
    SELECT LAST_INSERT_ID() AS created;
  END IF;
END$$

DROP PROCEDURE IF EXISTS sp_refresh_problem_stats$$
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

DROP PROCEDURE IF EXISTS sp_rejudge$$
CREATE PROCEDURE sp_rejudge(p_sid INT,p_cid INT)
BEGIN
  DECLARE pid INT;
  UPDATE submit SET version_no=version_no+1,status=6 WHERE id=p_sid AND status NOT IN(6,7);
  IF ROW_COUNT()=1 THEN
    SELECT problem_id INTO pid FROM submit WHERE id=p_sid;
    CALL sp_refresh_problem_stats(pid,p_cid);
    SELECT 1 AS queued;
  ELSE
    SELECT 0 AS queued;
  END IF;
END$$

DROP PROCEDURE IF EXISTS sp_claim_judge_job$$
CREATE PROCEDURE sp_claim_judge_job(p_node VARCHAR(60))
BEGIN
  DECLARE is_paused INT DEFAULT 1;
  DECLARE sid,ver,nid,locked_id INT;
  SELECT paused INTO is_paused FROM queue_control WHERE id=1 FOR SHARE;
  IF is_paused=0 THEN
    SELECT id INTO nid FROM judge_node WHERE node_name=p_node;
    IF nid IS NOT NULL THEN
      SELECT submit_id,version_no INTO sid,ver FROM judge_job FORCE INDEX(idx_job_claim)
        WHERE status=6 ORDER BY queued_at,submit_id LIMIT 1 FOR UPDATE SKIP LOCKED;
    END IF;
  END IF;
  IF sid IS NOT NULL THEN
    SELECT s.id INTO locked_id FROM submit s
      WHERE s.id=sid AND s.version_no=ver AND s.status=6 FOR UPDATE;
    IF locked_id IS NULL THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='评测任务与提交版本不符'; END IF;
    UPDATE judge_job SET status=7,attempt=attempt+1,node_id=nid,started_at=NOW(3),
      lease_until=NOW(3)+INTERVAL 60 SECOND,diagnostic=NULL
      WHERE submit_id=sid AND version_no=ver;
    UPDATE submit SET status=7 WHERE id=sid;
  END IF;
  SELECT s.id,s.version_no,j.node_id,j.attempt,s.problem_id,s.contest_id,s.lang,s.submit_code_path,p.time_ms,p.memory_mb
    FROM submit s JOIN problem p ON p.id=s.problem_id JOIN judge_job j ON j.submit_id=s.id AND j.version_no=s.version_no
    WHERE s.id=sid AND j.version_no=ver FOR UPDATE OF s,j;
END$$

DROP PROCEDURE IF EXISTS sp_finish_judge_job$$
CREATE PROCEDURE sp_finish_judge_job(p_sid INT,p_ver INT,p_attempt INT,p_node INT,p_verdict INT,p_cases JSON)
finish: BEGIN
  DECLARE pid,cid,outcome INT;
  DECLARE hint VARCHAR(1000);
  SELECT s.problem_id,s.contest_id INTO pid,cid FROM judge_job j JOIN submit s
    ON s.id=j.submit_id AND s.version_no=j.version_no
    WHERE j.submit_id=p_sid AND j.version_no=p_ver AND j.attempt=p_attempt AND j.node_id=p_node
      AND j.lease_until>NOW(3) AND j.status=7 AND s.status=7 FOR UPDATE;
  IF pid IS NULL THEN LEAVE finish; END IF;
  IF p_verdict NOT IN (0,1,2,3,4,5,8) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='无效评测状态'; END IF;
  SET outcome=IF(p_verdict=8 AND p_attempt<3,6,p_verdict);
  IF p_verdict<>8 THEN
    INSERT INTO judge_case(submit_id,version_no,case_id,status,time_ms,memory_kb)
      SELECT p_sid,p_ver,t.cid,t.verdict,t.ms,t.kb FROM JSON_TABLE(p_cases,'$[*]' COLUMNS(
        cid INT PATH '$.caseId',verdict INT PATH '$.status',ms INT PATH '$.timeMs',kb INT PATH '$.memoryKb')) t
        JOIN test_case tc ON tc.id=t.cid AND tc.problem_id=pid;
    IF ROW_COUNT()<>JSON_LENGTH(p_cases) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='测试点不属于该题'; END IF;
  END IF;
  SET hint=CASE outcome WHEN 8 THEN '隔离评测服务异常，请联系管理员重测'
    WHEN 5 THEN '编译失败，请检查语法及入口类' WHEN 0 THEN NULL WHEN 6 THEN NULL
    ELSE CONCAT('首个失败点 #',JSON_LENGTH(p_cases)) END;
  UPDATE judge_job SET status=outcome,lease_until=NULL,finished_at=IF(outcome=6,NULL,NOW(3)),diagnostic=hint
    WHERE submit_id=p_sid AND version_no=p_ver;
  UPDATE submit SET status=outcome WHERE id=p_sid AND version_no=p_ver;
  IF outcome<>6 THEN CALL sp_refresh_problem_stats(pid,cid); END IF;
END$$

-- RatingPolicy supplies deltas. Apply only the difference from the prior settlement.
DROP PROCEDURE IF EXISTS sp_finalize_contest$$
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

DROP PROCEDURE IF EXISTS sp_send_announcement$$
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

-- Six result sets in StatsMapper order. A temporary table is scoped to this connection.
DROP PROCEDURE IF EXISTS sp_get_statistics$$
CREATE PROCEDURE sp_get_statistics(p_subject VARCHAR(16),p_id INT,p_keyword TEXT,p_from DATETIME(6),
 p_to DATETIME(6),p_cid INT,p_diff INT,p_tags JSON)
BEGIN
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    DROP TEMPORARY TABLE IF EXISTS sift_stats_rows;
    RESIGNAL;
  END;
  CREATE TEMPORARY TABLE sift_stats_rows AS
    SELECT s.user_id,s.problem_id,s.status,s.submit_time,s.lang,p.difficulty
    FROM v_effective_submission s JOIN problem p ON p.id=s.problem_id
    WHERE ((p_subject='users' AND s.user_id=p_id)
      OR (p_subject='teams' AND EXISTS(SELECT 1 FROM membership m
          WHERE m.id=s.membership_id AND m.group_id=p_id AND m.left_at IS NULL))
      OR (p_subject='problems' AND s.problem_id=p_id)
      OR (p_subject='contests' AND s.contest_id=p_id AND s.kind='CONTEST'))
      AND p.title LIKE CONCAT('%',p_keyword,'%')
      AND (p_from IS NULL OR s.submit_time>=p_from) AND (p_to IS NULL OR s.submit_time<p_to)
      AND (p_cid IS NULL OR s.contest_id=p_cid) AND (p_diff IS NULL OR p.difficulty=p_diff)
      AND NOT EXISTS(SELECT 1 FROM JSON_TABLE(p_tags,'$[*]' COLUMNS(tag INT PATH '$')) t
                     WHERE NOT EXISTS(SELECT 1 FROM label WHERE problem_id=p.id AND algorithm_id=t.tag));
  SELECT COUNT(*) submissions,COUNT(IF(status=0,1,NULL)) accepted,COUNT(DISTINCT IF(status=0,problem_id,NULL)) solved,
    COUNT(DISTINCT user_id) tried,COUNT(DISTINCT IF(status=0,user_id,NULL)) passed,
    SUM(status=0)/NULLIF(COUNT(*),0) passRate FROM sift_stats_rows;
  SELECT lang,COUNT(*) amount FROM sift_stats_rows GROUP BY lang ORDER BY lang;
  SELECT difficulty,COUNT(DISTINCT problem_id) solved FROM sift_stats_rows WHERE status=0 GROUP BY difficulty;
  SELECT a.title,COUNT(DISTINCT l.problem_id) solved FROM label l JOIN algorithm a ON a.id=l.algorithm_id
    WHERE l.problem_id IN(SELECT problem_id FROM sift_stats_rows WHERE status=0) GROUP BY a.id;
  IF p_subject='users' AND p_keyword='' AND p_from IS NULL AND p_to IS NULL AND p_cid IS NULL
    AND p_diff IS NULL AND JSON_LENGTH(p_tags)=0 THEN
    SELECT stat_date label,submit_count submissions,accepted_count accepted FROM v_user_daily_stats
      WHERE user_id=p_id ORDER BY stat_date;
  ELSE
    SELECT DATE(submit_time) label,COUNT(*) submissions,SUM(status=0) accepted FROM sift_stats_rows
      GROUP BY DATE(submit_time) ORDER BY label;
  END IF;
  SELECT problem_id problemId,COUNT(*) submissions,SUM(status=0) accepted,COUNT(DISTINCT user_id) tried,
    COUNT(DISTINCT IF(status=0,user_id,NULL)) passed,MIN(IF(status=0,submit_time,NULL)) firstAc
    FROM sift_stats_rows GROUP BY problem_id ORDER BY problem_id;
  DROP TEMPORARY TABLE sift_stats_rows;
END$$
DELIMITER ;
