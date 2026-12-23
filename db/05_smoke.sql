-- Empty test database only. All passwords are unusable. Results are fixtures.
SET time_zone='+00:00';
START TRANSACTION;
INSERT INTO `user`(id,role,name,nkname,pwd,username) VALUES
 (1,1,'T','T','!','teacher'),(2,0,'A','A','!','alice'),(3,0,'B','B','!','bob');
INSERT INTO teacher VALUES(1,'T1','S');
INSERT INTO `group`(id,captain_id,name) VALUES(1,1,'G');
INSERT INTO student(user_id,stu_id,school,group_id) VALUES(2,'S2','S',1),(3,'S3','S',1);
INSERT INTO membership(id,group_id,user_id,joined_at) VALUES(1,1,2,'2026-01-01'),(2,1,3,'2026-01-01');
INSERT INTO problem(id,creator,title,desc_path,difficulty) VALUES(1,1,'A','a',1),(2,1,'B','b',2);
INSERT INTO contest(id,title,creator,desc_path,register_begin_time,register_end_time,contest_begin_time,contest_end_time,group_id,state,makeup_open)
 VALUES(1,'C',1,'c','2026-01-01','2026-01-02','2026-01-03 10:00','2026-01-03 11:00',1,'PUBLISHED',1);
INSERT INTO contest_lang VALUES(1,1);
INSERT INTO contest_problem(id,title,contest_id,problem_id) VALUES(1,'A',1,1),(2,'B',1,2);
INSERT INTO `register`(user_id,contest_id,membership_id) VALUES(2,1,1),(3,1,2);
INSERT INTO submit(user_id,problem_id,contest_id,submit_time,submit_code_path,lang,status,kind,membership_id,request_id) VALUES
 (2,1,1,'2026-01-03 10:01','a',1,1,'CONTEST',1,UUID()),
 (2,1,1,'2026-01-03 10:05','b',1,0,'CONTEST',1,UUID()),
 (2,1,1,'2026-01-03 10:06','c',1,0,'CONTEST',1,UUID()),
 (2,2,1,'2026-01-03 11:01','d',1,0,'MAKEUP',1,UUID());
SELECT * FROM v_live_rank ORDER BY solved DESC,penalty,user_id;
SELECT * FROM v_team_score;
SELECT * FROM v_makeup;
SELECT IF((SELECT COUNT(*) FROM v_live_rank WHERE user_id=2 AND solved=1 AND penalty=25)=1
 AND (SELECT COUNT(*) FROM v_live_rank WHERE user_id=3 AND solved=0 AND penalty=0)=1
 AND (SELECT points FROM v_team_score WHERE user_id=2)=30
 AND (SELECT passed FROM v_problem_people WHERE problem_id=1)=1
 AND (SELECT COUNT(*) FROM v_makeup WHERE done_at IS NOT NULL)=1,'PASS','FAIL') AS scoring;
UPDATE `register` SET state='INVALID',invalid_reason='test' WHERE user_id=2;
SELECT IF((SELECT COUNT(*) FROM v_live_rank)=1 AND (SELECT points FROM v_team_score WHERE user_id=2)=0,'PASS','FAIL') AS invalidation;
UPDATE `register` SET state='APPROVED',invalid_reason=NULL WHERE user_id=2;
UPDATE membership SET left_at=NOW(3) WHERE id=1;
INSERT INTO membership(group_id,user_id) VALUES(1,2);
SELECT IF((SELECT points FROM v_team_score WHERE user_id=2)=0,'PASS','FAIL') AS rejoin;
ROLLBACK;
