INSERT INTO queue_control(id,paused) VALUES(1,0);

-- Effective contest submissions after the latest judging result.
CREATE VIEW v_valid AS
 SELECT s.* FROM submit s JOIN `register` r ON r.user_id=s.user_id AND r.contest_id=s.contest_id
 JOIN contest c ON c.id=s.contest_id
 WHERE s.kind='CONTEST' AND s.eligible=1 AND r.state='APPROVED'
 AND c.state IN ('PUBLISHED','ARCHIVED') AND s.submit_time>=c.contest_begin_time
 AND s.submit_time<c.contest_end_time AND s.status BETWEEN 0 AND 5;

CREATE VIEW v_first AS
 SELECT a.contest_id,a.user_id,a.problem_id,a.submit_time,a.id
 FROM v_valid a LEFT JOIN v_valid b ON b.contest_id=a.contest_id AND b.user_id=a.user_id
 AND b.problem_id=a.problem_id AND b.status=0 AND (b.submit_time<a.submit_time
 OR (b.submit_time=a.submit_time AND b.id<a.id))
 WHERE a.status=0 AND b.id IS NULL;

CREATE VIEW v_penalty AS
 SELECT f.contest_id,f.user_id,f.problem_id,
 TIMESTAMPDIFF(MINUTE,c.contest_begin_time,f.submit_time)+20*COUNT(w.id) AS minutes_used
 FROM v_first f JOIN contest c ON c.id=f.contest_id
 LEFT JOIN v_valid w ON w.contest_id=f.contest_id AND w.user_id=f.user_id
 AND w.problem_id=f.problem_id AND w.status BETWEEN 1 AND 5
 AND (w.submit_time<f.submit_time OR (w.submit_time=f.submit_time AND w.id<f.id))
 GROUP BY f.contest_id,f.user_id,f.problem_id,c.contest_begin_time,f.submit_time;

CREATE VIEW v_live_rank AS
 SELECT r.contest_id,r.user_id,COUNT(p.problem_id) solved,COALESCE(SUM(p.minutes_used),0) penalty
 FROM `register` r LEFT JOIN v_penalty p ON p.contest_id=r.contest_id AND p.user_id=r.user_id
 JOIN contest c ON c.id=r.contest_id
 WHERE r.state='APPROVED' AND c.state IN ('PUBLISHED','ARCHIVED')
 GROUP BY r.contest_id,r.user_id;

CREATE VIEW v_problem_people AS
 SELECT contest_id,problem_id,COUNT(DISTINCT user_id) tried,
 COUNT(DISTINCT IF(status=0,user_id,NULL)) passed FROM v_valid GROUP BY contest_id,problem_id;

CREATE VIEW v_team_score AS
 SELECT m.group_id,m.user_id,COALESCE(SUM(CASE p.difficulty WHEN 1 THEN 10 WHEN 2 THEN 20 WHEN 3 THEN 30 ELSE 0 END),0) points
 FROM membership m LEFT JOIN problem p ON EXISTS (
 SELECT 1 FROM submit s LEFT JOIN `register` r ON r.user_id=s.user_id AND r.contest_id=s.contest_id
 LEFT JOIN contest c ON c.id=s.contest_id
 WHERE s.membership_id=m.id AND s.problem_id=p.id AND s.status=0 AND s.eligible=1
 AND (s.contest_id IS NULL OR (r.state='APPROVED' AND c.state IN ('PUBLISHED','ARCHIVED'))))
 WHERE m.left_at IS NULL GROUP BY m.group_id,m.user_id;

CREATE VIEW v_makeup AS
 SELECT r.user_id,r.contest_id,cp.problem_id,r.membership_id,MIN(s.submit_time) AS done_at
 FROM `register` r JOIN contest c ON c.id=r.contest_id
 JOIN membership m ON m.id=r.membership_id AND m.group_id=c.group_id AND m.left_at IS NULL
 JOIN contest_problem cp ON cp.contest_id=c.id
 LEFT JOIN v_first f ON f.contest_id=c.id AND f.user_id=r.user_id AND f.problem_id=cp.problem_id
 LEFT JOIN submit s ON s.contest_id=c.id AND s.user_id=r.user_id AND s.problem_id=cp.problem_id
 AND s.kind='MAKEUP' AND s.status=0 AND s.eligible=1 AND s.membership_id=m.id
 WHERE r.state='APPROVED' AND c.state IN ('PUBLISHED','ARCHIVED') AND c.makeup_open=1 AND f.id IS NULL
 GROUP BY r.user_id,r.contest_id,cp.problem_id,r.membership_id;
