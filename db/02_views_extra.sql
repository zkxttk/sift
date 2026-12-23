-- SIFT: read models. Existing seven scoring views must already exist.
SET NAMES utf8mb4;

CREATE OR REPLACE VIEW v_user_detail AS
SELECT u.id,u.username,u.name,u.nkname nickname,u.profile,u.role,u.status,
       CASE u.role WHEN 0 THEN s.school WHEN 1 THEN t.school END school,
       IF(u.role=0,s.stu_id,NULL) stuId,IF(u.role=1,t.teacher_id,NULL) teacherId,
       IF(u.role=0,s.rating,NULL) rating,s.group_id groupId,
       COALESCE(s.school,t.school,'') search_school
FROM user u LEFT JOIN student s ON s.user_id=u.id LEFT JOIN teacher t ON t.user_id=u.id
WHERE u.deleted_at IS NULL;

-- Includes practice and makeup. v_valid has stricter contest time and kind filters.
CREATE OR REPLACE VIEW v_effective_submission AS
SELECT s.id,s.user_id,s.problem_id,s.contest_id,s.submit_time,s.lang,s.status,s.kind,s.membership_id
FROM submit s WHERE s.eligible=1 AND s.status BETWEEN 0 AND 5
 AND (s.contest_id IS NULL OR EXISTS (
   SELECT 1 FROM register r JOIN contest c ON c.id=r.contest_id
   WHERE r.user_id=s.user_id AND r.contest_id=s.contest_id AND r.state='APPROVED'
     AND c.state IN ('PUBLISHED','ARCHIVED')));

CREATE OR REPLACE VIEW v_team_member AS
SELECT m.id,m.group_id,g.name group_name,m.user_id,m.joined_at,u.nkname nickname,s.stu_id
FROM membership m JOIN `group` g ON g.id=m.group_id
JOIN student s ON s.user_id=m.user_id JOIN user u ON u.id=m.user_id
WHERE m.left_at IS NULL AND g.deleted_at IS NULL;

CREATE OR REPLACE VIEW v_problem_detail AS
SELECT p.id,p.creator,p.title,p.difficulty,p.is_public,p.time_ms,p.memory_mb,p.deleted_at,
       p.submit_cnt,p.pass_cnt/NULLIF(p.submit_cnt,0) pass_rate,
       (SELECT GROUP_CONCAT(a.title ORDER BY a.id) FROM algorithm a
        JOIN label l ON l.algorithm_id=a.id WHERE l.problem_id=p.id) tags
FROM problem p;

CREATE OR REPLACE VIEW v_contest_detail AS
SELECT c.id,c.creator creatorId,c.title,c.group_id groupId,IF(c.is_public,'PUBLIC','PRIVATE') visibility,
 c.frozen_time frozenTime,c.register_begin_time registerBeginTime,c.register_end_time registerEndTime,
 c.contest_begin_time contestBeginTime,c.contest_end_time contestEndTime,c.is_rated isRated,
 c.rating_limit ratingLimit,c.makeup_open makeupOpen,c.state,c.final_version finalVersion,c.finalized_at finalizedAt,
 CASE WHEN c.state<>'PUBLISHED' THEN c.state WHEN NOW(3)<c.register_begin_time THEN 'UPCOMING'
      WHEN NOW(3)<c.register_end_time THEN 'REGISTERING' WHEN NOW(3)<c.contest_begin_time THEN 'WAITING'
      WHEN NOW(3)<c.contest_end_time THEN 'RUNNING' ELSE 'ENDED' END phase
FROM contest c WHERE c.deleted_at IS NULL;

CREATE OR REPLACE VIEW v_submission_detail AS
SELECT s.id,s.user_id userId,s.problem_id problemId,s.contest_id contestId,s.kind,s.lang,s.status,
 s.submit_time submitTime,s.version_no versionNo,j.diagnostic,
 (SELECT MAX(time_ms) FROM judge_case WHERE submit_id=s.id AND version_no=s.version_no) timeMs,
 (SELECT MAX(memory_kb) FROM judge_case WHERE submit_id=s.id AND version_no=s.version_no) memoryKb
FROM submit s LEFT JOIN judge_job j ON j.submit_id=s.id AND j.version_no=s.version_no;

CREATE OR REPLACE VIEW v_contest_rank AS
SELECT v.*, RANK() OVER(PARTITION BY contest_id ORDER BY solved DESC,penalty) position_no FROM v_live_rank v;

CREATE OR REPLACE VIEW v_user_daily_stats AS
SELECT user_id,DATE(submit_time) stat_date,COUNT(*) submit_count,SUM(status=0) accepted_count,
 COUNT(DISTINCT IF(status=0,problem_id,NULL)) solved_count
FROM v_effective_submission GROUP BY user_id,DATE(submit_time);

CREATE OR REPLACE VIEW v_judge_monitor AS
SELECT n.id,n.node_name,n.heartbeat_at,IFNULL(n.heartbeat_at>=NOW(3)-INTERVAL 30 SECOND,0) online,
 q.paused,COUNT(IF(j.status=7,1,NULL)) running_count,COUNT(IF(j.status BETWEEN 0 AND 5,1,NULL)) finished_count,
 COUNT(IF(j.status=8,1,NULL)) failed_count
FROM judge_node n JOIN queue_control q ON q.id=1 LEFT JOIN judge_job j ON j.node_id=n.id
GROUP BY n.id,n.node_name,n.heartbeat_at,q.paused;

CREATE OR REPLACE VIEW v_problem_export AS
SELECT id,title,creator,desc_path,difficulty,time_ms,memory_mb,is_public,
 (SELECT JSON_ARRAYAGG(a.title) FROM label l JOIN algorithm a ON a.id=l.algorithm_id
  WHERE l.problem_id=p.id) tag_names
FROM problem p WHERE deleted_at IS NULL;
