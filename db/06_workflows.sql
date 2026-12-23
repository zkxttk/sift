-- Empty test database only. The entire fixture, including the queue and messages, rolls back.
SET time_zone='+00:00';
START TRANSACTION;
CALL sp_create_user('coach','T','T','!',1,'T1','S');
SET @coach=LAST_INSERT_ID();
CALL sp_create_user('alice','A','A','!',0,'S2','S');
SET @alice=LAST_INSERT_ID();
CALL sp_create_user('bob','B','B','!',0,'S3','S');
SET @bob=LAST_INSERT_ID();
INSERT INTO `group`(captain_id,name) VALUES(@coach,'Demo');
SET @gid=LAST_INSERT_ID();
INSERT INTO group_apply(group_id,user_id) VALUES(@gid,@alice);
SET @aid=LAST_INSERT_ID();
CALL sp_review_application('APPROVED',@coach,@aid,@gid);
CALL sp_review_application('APPROVED',@coach,@aid,@gid);
SELECT IF((SELECT group_id FROM student WHERE user_id=@alice)=@gid AND
  (SELECT COUNT(*) FROM message WHERE reciver=@alice)=1,'PASS','FAIL') AS approval_once;
UPDATE membership SET left_at=NOW(3) WHERE user_id=@alice;
SELECT IF((SELECT group_id FROM student WHERE user_id=@alice) IS NULL,'PASS','FAIL') AS leave_sync;
CALL sp_join_team(@gid,@alice,@coach,NULL);
INSERT INTO group_apply(group_id,user_id) VALUES(@gid,@bob);
CALL sp_review_application('REJECTED',@coach,LAST_INSERT_ID(),@gid);
SELECT IF((SELECT COUNT(*) FROM message WHERE reciver=@bob AND kind='TEAM')=1
 AND NOT EXISTS(SELECT 1 FROM membership WHERE user_id=@bob),'PASS','FAIL') AS rejection_without_join;
INSERT INTO group_apply(group_id,user_id) VALUES(@gid,@bob);
UPDATE user SET deleted_at=NOW(3) WHERE id=@bob;
SELECT IF((SELECT state FROM group_apply WHERE user_id=@bob AND reviewer IS NULL)='CLOSED','PASS','FAIL') AS account_cleanup;
CALL sp_save_problem(NULL,@coach,'A','file',0,1,1000,256,'[]');
SET @pid=LAST_INSERT_ID();
CALL sp_replace_cases(@pid,0,'[{"seq":10001,"input":"a","output":"b"},{"seq":10002,"input":"c","output":"d"}]');
CALL sp_import_problem(@pid,@coach,1);
SET @cases=(SELECT JSON_ARRAYAGG(JSON_OBJECT('caseId',id,'status',0,'timeMs',seq-10000,'memoryKb',10100-seq))
  FROM test_case WHERE problem_id=@pid);
INSERT INTO judge_node(node_name,heartbeat_at) VALUES('Test',NOW(3));
SET @node=LAST_INSERT_ID();
CALL sp_submit_code(@alice,@pid,NULL,'source',1,'PRACTICE',NULL,UUID(),1);
SET @sid=LAST_INSERT_ID();
UPDATE queue_control SET paused=1 WHERE id=1;
CALL sp_claim_judge_job('Test');
SELECT IF((SELECT COUNT(*) FROM judge_job WHERE submit_id=@sid AND status=6)=1,'PASS','FAIL') AS pause_gate;
UPDATE queue_control SET paused=0 WHERE id=1;
CALL sp_claim_judge_job('Test');
CALL sp_finish_judge_job(@sid,1,2,@node,0,@cases);
SELECT IF((SELECT status FROM submit WHERE id=@sid)=7 AND (SELECT COUNT(*) FROM judge_case)=0,'PASS','FAIL') AS stale_worker;
CALL sp_finish_judge_job(@sid,1,1,@node,0,@cases);
CALL sp_finish_judge_job(@sid,1,1,@node,0,@cases);
SELECT IF((SELECT COUNT(*) FROM v_submission_detail WHERE id=@sid AND timeMs=2 AND memoryKb=99)=1
  AND (SELECT pass_cnt FROM problem WHERE id=@pid)=1
  AND (SELECT COUNT(*) FROM message WHERE kind='RESULT')=1,'PASS','FAIL') AS batch_and_notification;
CALL sp_get_statistics('users',@alice,'',NULL,NULL,NULL,NULL,'[]');
CALL sp_rejudge(@sid,0);
CALL sp_rejudge(@sid,0);
SELECT IF((SELECT COUNT(*) FROM judge_job WHERE submit_id=@sid)=2 AND
 (SELECT COUNT(*) FROM v_submission_detail WHERE id=@sid AND timeMs IS NULL AND versionNo=2)=1
 AND (SELECT pass_cnt FROM problem WHERE id=@pid)=0,'PASS','FAIL') AS rejudge_history;
CALL sp_claim_judge_job('Test');
CALL sp_finish_judge_job(@sid,1,1,@node,0,@cases);
SELECT IF((SELECT status FROM submit WHERE id=@sid)=7
 AND (SELECT COUNT(*) FROM judge_case WHERE submit_id=@sid AND version_no=2)=0,'PASS','FAIL') AS stale_version;
CALL sp_finish_judge_job(@sid,2,1,@node,8,'[]');
SELECT IF((SELECT COUNT(*) FROM judge_job WHERE submit_id=@sid)=2 AND
 (SELECT COUNT(*) FROM message WHERE kind='RESULT')=1,'PASS','FAIL') AS retry_same_version;
INSERT INTO contest(title,creator,desc_path,is_public,register_begin_time,register_end_time,contest_begin_time,contest_end_time,state)
 VALUES('C',@coach,'path',1,'2020-01-01','2020-01-02','2020-01-03','2020-01-04','PUBLISHED');
SET @cid=LAST_INSERT_ID();
INSERT INTO register(user_id,contest_id) VALUES(@alice,@cid);
SAVEPOINT before_cancel;
UPDATE contest SET state='CANCELLED' WHERE id=@cid;
SELECT IF((SELECT COUNT(*) FROM message WHERE kind='REGISTRATION')=1,'PASS','FAIL') AS cancel_notice;
ROLLBACK TO before_cancel;
SET @rank=JSON_ARRAY(JSON_OBJECT('uid',@alice,'reason','RATED','delta',50,'positionNo',1,'solved',1,'penalty',0));
CALL sp_finalize_contest(@cid,1,@rank);
UPDATE contest SET finalized_at=NULL WHERE id=@cid;
CALL sp_finalize_contest(@cid,2,@rank);
SELECT IF((SELECT rating FROM student WHERE user_id=@alice)=1050,'PASS','FAIL') AS settlement_difference;
ROLLBACK;
SELECT IF((SELECT COUNT(*) FROM user)=0 AND (SELECT COUNT(*) FROM message)=0 AND
 (SELECT COUNT(*) FROM judge_job)=0,'PASS','FAIL') AS full_rollback;
