SET NAMES utf8mb4;
DELIMITER $$

DROP TRIGGER IF EXISTS trg_user_disable_cleanup$$
CREATE TRIGGER trg_user_disable_cleanup AFTER UPDATE ON user FOR EACH ROW
BEGIN
  IF OLD.deleted_at IS NULL AND NEW.deleted_at IS NOT NULL THEN
    UPDATE group_apply SET state='CLOSED',reviewed_at=NOW(3) WHERE user_id=NEW.id AND state='PENDING';
  END IF;
END$$

DROP TRIGGER IF EXISTS trg_membership_join$$
CREATE TRIGGER trg_membership_join AFTER INSERT ON membership FOR EACH ROW
BEGIN
  IF NEW.left_at IS NULL THEN
    UPDATE student SET group_id=NEW.group_id WHERE user_id=NEW.user_id;
  END IF;
END$$

DROP TRIGGER IF EXISTS trg_membership_leave$$
CREATE TRIGGER trg_membership_leave AFTER UPDATE ON membership FOR EACH ROW
BEGIN
  IF OLD.left_at IS NULL AND NEW.left_at IS NOT NULL THEN
    UPDATE student SET group_id=NULL WHERE user_id=OLD.user_id AND group_id=OLD.group_id;
  END IF;
END$$

-- Preserve soft deletion, score refresh and draft publication.
DROP TRIGGER IF EXISTS trg_problem_before_edit$$
CREATE TRIGGER trg_problem_before_edit BEFORE UPDATE ON problem FOR EACH ROW
BEGIN
  IF (NEW.title<>OLD.title OR NEW.desc_path<>OLD.desc_path OR NEW.difficulty<>OLD.difficulty
      OR NEW.time_ms<>OLD.time_ms OR NEW.memory_mb<>OLD.memory_mb)
     AND (EXISTS(SELECT 1 FROM submit WHERE problem_id=OLD.id)
       OR EXISTS(SELECT 1 FROM contest_problem cp JOIN contest c ON c.id=cp.contest_id
                 WHERE cp.problem_id=OLD.id AND c.state<>'DRAFT')) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='已使用的题目不可修改';
  END IF;
END$$

DROP TRIGGER IF EXISTS trg_contest_cancel$$
CREATE TRIGGER trg_contest_cancel AFTER UPDATE ON contest FOR EACH ROW
BEGIN
  IF OLD.state<>'CANCELLED' AND NEW.state='CANCELLED' THEN
    INSERT INTO message(reciver,content,kind,event_key,target_id)
      SELECT user_id,'比赛已取消','REGISTRATION',CONCAT('cancel',contest_id),contest_id
      FROM register WHERE contest_id=NEW.id ON DUPLICATE KEY UPDATE id=message.id;
  END IF;
END$$

DROP TRIGGER IF EXISTS trg_submit_enqueue$$
CREATE TRIGGER trg_submit_enqueue AFTER INSERT ON submit FOR EACH ROW
BEGIN
  IF NEW.status=6 THEN
    INSERT INTO judge_job(submit_id,version_no) VALUES(NEW.id,NEW.version_no);
  END IF;
END$$

DROP TRIGGER IF EXISTS trg_submit_rejudge$$
CREATE TRIGGER trg_submit_rejudge AFTER UPDATE ON submit FOR EACH ROW
BEGIN
  IF NEW.version_no=OLD.version_no+1 AND NEW.status=6 THEN
    INSERT INTO judge_job(submit_id,version_no) VALUES(NEW.id,NEW.version_no);
  END IF;
END$$

-- Recovery writes status 8 without a worker verdict. Only notify for accepted worker completions.
DROP TRIGGER IF EXISTS trg_judge_finish_notify$$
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

DROP TRIGGER IF EXISTS trg_application_notify$$
CREATE TRIGGER trg_application_notify AFTER UPDATE ON group_apply FOR EACH ROW
BEGIN
  IF OLD.state='PENDING' AND NEW.state IN ('REJECTED','APPROVED') THEN
    INSERT INTO message(reciver,kind,event_key,content,target_id)
    VALUES(NEW.user_id,'TEAM',CONCAT(IF(NEW.state='APPROVED','approve','reject'),NEW.id),
      IF(NEW.state='APPROVED',CONCAT('已加入团队 #',NEW.group_id),'入队申请未通过'),NEW.group_id)
    ON DUPLICATE KEY UPDATE id=message.id;
  END IF;
END$$
DELIMITER ;
