SET NAMES utf8mb4;
SET time_zone = '+00:00';

CREATE TABLE `user` (
  `id` INT AUTO_INCREMENT PRIMARY KEY,
  `role` INT NOT NULL DEFAULT 0,
  `name` VARCHAR(10) NOT NULL,
  `nkname` VARCHAR(10) NOT NULL,
  `profile` VARCHAR(100),
  `pwd` VARCHAR(100) NOT NULL,
  `status` INT NOT NULL DEFAULT 0,
  `username` VARCHAR(32) NOT NULL UNIQUE,
  `failed_count` INT NOT NULL DEFAULT 0,
  `locked_until` DATETIME(3),
  `last_login_at` DATETIME(3),
  `last_ip` VARCHAR(45),
  `deleted_at` DATETIME(3)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='账号';

CREATE TABLE `teacher` (
  `user_id` INT NOT NULL PRIMARY KEY,
  `teacher_id` VARCHAR(20) NOT NULL UNIQUE,
  `school` VARCHAR(20) NOT NULL,
  FOREIGN KEY (`user_id`) REFERENCES `user`(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='教师';

CREATE TABLE `admin` (
  `user_id` INT NOT NULL PRIMARY KEY,
  FOREIGN KEY (`user_id`) REFERENCES `user`(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='管理员';

CREATE TABLE `group` (
  `id` INT AUTO_INCREMENT PRIMARY KEY,
  `captain_id` INT NOT NULL,
  `name` VARCHAR(40) NOT NULL UNIQUE,
  `capacity` INT NOT NULL DEFAULT 400,
  `created_at` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  `deleted_at` DATETIME(3),
  FOREIGN KEY (`captain_id`) REFERENCES `teacher`(user_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='团队';

CREATE TABLE `student` (
  `user_id` INT NOT NULL PRIMARY KEY,
  `stu_id` VARCHAR(10) NOT NULL UNIQUE,
  `school` VARCHAR(20) NOT NULL,
  `rating` INT NOT NULL DEFAULT 1000,
  `group_id` INT,
  FOREIGN KEY (`user_id`) REFERENCES `user`(id),
  FOREIGN KEY (`group_id`) REFERENCES `group`(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='学生';

CREATE TABLE `login_log` (
  `id` INT AUTO_INCREMENT PRIMARY KEY,
  `user_id` INT,
  `identifier` VARCHAR(32) NOT NULL,
  `ip` VARCHAR(45) NOT NULL,
  `result` VARCHAR(24) NOT NULL,
  `created_at` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  INDEX(user_id,created_at),
  FOREIGN KEY (`user_id`) REFERENCES `user`(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='登录尝试';

CREATE TABLE `audit_log` (
  `id` INT AUTO_INCREMENT PRIMARY KEY,
  `actor_id` INT NOT NULL,
  `action` VARCHAR(40) NOT NULL,
  `target` VARCHAR(80) NOT NULL,
  `detail` TEXT NOT NULL,
  `created_at` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  INDEX(target,created_at),
  FOREIGN KEY (`actor_id`) REFERENCES `user`(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='操作审计';

CREATE TABLE `group_apply` (
  `id` INT AUTO_INCREMENT PRIMARY KEY,
  `group_id` INT NOT NULL,
  `user_id` INT NOT NULL,
  `state` VARCHAR(16) NOT NULL DEFAULT 'PENDING',
  `created_at` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  `reviewer` INT,
  `reviewed_at` DATETIME(3),
  `pending` INT GENERATED ALWAYS AS (IF(state='PENDING',1,NULL)) STORED,
  UNIQUE(group_id,user_id,pending),
  FOREIGN KEY (`group_id`) REFERENCES `group`(id),
  FOREIGN KEY (`user_id`) REFERENCES `student`(user_id),
  FOREIGN KEY (`reviewer`) REFERENCES `user`(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='入队申请';

CREATE TABLE `membership` (
  `id` INT AUTO_INCREMENT PRIMARY KEY,
  `group_id` INT NOT NULL,
  `user_id` INT NOT NULL,
  `joined_at` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  `left_at` DATETIME(3),
  `active_user` INT GENERATED ALWAYS AS (IF(left_at IS NULL,user_id,NULL)) STORED,
  UNIQUE(active_user),
  INDEX(group_id,left_at),
  UNIQUE(id,user_id),
  FOREIGN KEY (`group_id`) REFERENCES `group`(id),
  FOREIGN KEY (`user_id`) REFERENCES `student`(user_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='入队期间';

CREATE TABLE `problem` (
  `id` INT AUTO_INCREMENT PRIMARY KEY,
  `creator` INT NOT NULL,
  `title` VARCHAR(20) NOT NULL,
  `desc_path` VARCHAR(100) NOT NULL,
  `is_public` BOOLEAN NOT NULL DEFAULT 0,
  `submit_cnt` INT NOT NULL DEFAULT 0,
  `pass_cnt` INT NOT NULL DEFAULT 0,
  `test_code_path` VARCHAR(100),
  `difficulty` INT NOT NULL,
  `time_ms` INT NOT NULL DEFAULT 2000,
  `memory_mb` INT NOT NULL DEFAULT 512,
  `created_at` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  `deleted_at` DATETIME(3),
  INDEX(is_public,deleted_at,difficulty),
  FOREIGN KEY (`creator`) REFERENCES `user`(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='题目';

CREATE TABLE `algorithm` (
  `id` INT AUTO_INCREMENT PRIMARY KEY,
  `title` VARCHAR(20) NOT NULL UNIQUE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='算法标签';

CREATE TABLE `label` (
  `problem_id` INT NOT NULL,
  `algorithm_id` INT NOT NULL,
  PRIMARY KEY(problem_id,algorithm_id),
  FOREIGN KEY (`problem_id`) REFERENCES `problem`(id),
  FOREIGN KEY (`algorithm_id`) REFERENCES `algorithm`(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='题目标签';

CREATE TABLE `tutorial` (
  `id` INT AUTO_INCREMENT PRIMARY KEY,
  `problem_id` INT NOT NULL,
  `creator` INT NOT NULL,
  `tutorial_path` VARCHAR(100) NOT NULL,
  `publish_time` DATETIME(3) NOT NULL,
  `deleted_at` DATETIME(3),
  FOREIGN KEY (`problem_id`) REFERENCES `problem`(id),
  FOREIGN KEY (`creator`) REFERENCES `user`(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='题解';

CREATE TABLE `test_case` (
  `id` INT AUTO_INCREMENT PRIMARY KEY,
  `problem_id` INT NOT NULL,
  `seq` INT NOT NULL,
  `is_sample` BOOLEAN NOT NULL DEFAULT 0,
  `input_path` VARCHAR(100) NOT NULL,
  `output_path` VARCHAR(100) NOT NULL,
  UNIQUE(problem_id,seq),
  FOREIGN KEY (`problem_id`) REFERENCES `problem`(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='测试点';

CREATE TABLE `contest` (
  `id` INT AUTO_INCREMENT PRIMARY KEY,
  `title` VARCHAR(20) NOT NULL,
  `creator` INT NOT NULL,
  `desc_path` VARCHAR(100) NOT NULL,
  `is_public` BOOLEAN NOT NULL DEFAULT 0,
  `rating_limit` INT,
  `frozen_time` INT NOT NULL DEFAULT 0,
  `register_begin_time` DATETIME(3) NOT NULL,
  `register_end_time` DATETIME(3) NOT NULL,
  `contest_begin_time` DATETIME(3) NOT NULL,
  `contest_end_time` DATETIME(3) NOT NULL,
  `group_id` INT,
   `is_rated` BOOLEAN NOT NULL DEFAULT 0,
  `rated_by` INT,
  `rated_at` DATETIME(3),
  FOREIGN KEY (rated_by) REFERENCES `admin`(user_id),
  `state` VARCHAR(16) NOT NULL DEFAULT 'DRAFT',
  `makeup_open` BOOLEAN NOT NULL DEFAULT 0,
  `final_version` INT NOT NULL DEFAULT 0,
  `frozen_board` JSON,
  `finalized_at` DATETIME(3),
  `deleted_at` DATETIME(3),
  INDEX(state,contest_end_time),
  FOREIGN KEY (`creator`) REFERENCES `user`(id),
  FOREIGN KEY (`group_id`) REFERENCES `group`(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='比赛';

CREATE TABLE `contest_lang` (
  `contest_id` INT NOT NULL,
  `lang` INT NOT NULL,
  PRIMARY KEY(contest_id,lang),
  FOREIGN KEY (`contest_id`) REFERENCES `contest`(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='比赛语言';

CREATE TABLE `register` (
  `user_id` INT NOT NULL,
  `contest_id` INT NOT NULL,
  `rating_deta` INT,
  `rating_before` INT,
  `rating_reason` VARCHAR(24),
  `state` VARCHAR(16) NOT NULL DEFAULT 'APPROVED',
  `joined_at` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  `membership_id` INT,
  `invalid_reason` VARCHAR(200),
  `final_rank` INT,
  `solved` INT,
  `penalty` INT,
  PRIMARY KEY(user_id,contest_id),
  FOREIGN KEY(membership_id,user_id) REFERENCES `membership`(id,user_id),
  INDEX(contest_id,state),
  FOREIGN KEY (`user_id`) REFERENCES `user`(id),
  FOREIGN KEY (`contest_id`) REFERENCES `contest`(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='报名与成绩';

CREATE TABLE `contest_problem` (
  `id` INT NOT NULL,
  `title` VARCHAR(20) NOT NULL,
  `contest_id` INT NOT NULL,
  `problem_id` INT NOT NULL,
  `submit_cnt` INT NOT NULL DEFAULT 0,
  `pass_cnt` INT NOT NULL DEFAULT 0,
  PRIMARY KEY(contest_id,problem_id),
  UNIQUE(contest_id,id),
  FOREIGN KEY (`contest_id`) REFERENCES `contest`(id),
  FOREIGN KEY (`problem_id`) REFERENCES `problem`(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='赛题';

CREATE TABLE `submit` (
  `id` INT AUTO_INCREMENT PRIMARY KEY,
  `user_id` INT NOT NULL,
  `problem_id` INT NOT NULL,
  `contest_id` INT,
  `submit_time` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  `submit_code_path` VARCHAR(100) NOT NULL,
  `lang` INT NOT NULL,
  `status` INT NOT NULL DEFAULT 6,
  `is_public` BOOLEAN NOT NULL DEFAULT 0,
  `kind` VARCHAR(12) NOT NULL DEFAULT 'PRACTICE',
  `membership_id` INT,
  `request_id` CHAR(36) NOT NULL,
  `eligible` BOOLEAN NOT NULL DEFAULT 1,
  `version_no` INT NOT NULL DEFAULT 1,
  UNIQUE(user_id,request_id),
  FOREIGN KEY(user_id,contest_id) REFERENCES `register`(user_id,contest_id),
  FOREIGN KEY(contest_id,problem_id) REFERENCES `contest_problem`(contest_id,problem_id),
  FOREIGN KEY(contest_id,lang) REFERENCES `contest_lang`(contest_id,lang),
  FOREIGN KEY(membership_id,user_id) REFERENCES `membership`(id,user_id),
  INDEX(contest_id,kind,user_id,problem_id,submit_time),
  INDEX(membership_id,status,problem_id),
  INDEX(user_id,submit_time),
  FOREIGN KEY (`user_id`) REFERENCES `user`(id),
  FOREIGN KEY (`problem_id`) REFERENCES `problem`(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='提交';

CREATE TABLE `judge_node` (
  `id` INT AUTO_INCREMENT PRIMARY KEY,
  `node_name` VARCHAR(60) NOT NULL UNIQUE,
  `heartbeat_at` DATETIME(3)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='评测节点';

CREATE TABLE `judge_job` (
  `submit_id` INT NOT NULL,
  `version_no` INT NOT NULL,
  `status` INT NOT NULL DEFAULT 6,
  `node_id` INT,
  `queued_at` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  `started_at` DATETIME(3),
  `lease_until` DATETIME(3),
  `finished_at` DATETIME(3),
  `attempt` INT NOT NULL DEFAULT 0,
  `diagnostic` VARCHAR(1000),
  PRIMARY KEY(submit_id,version_no),
  INDEX(status,lease_until,queued_at),
  INDEX idx_job_claim(status,queued_at,submit_id),
  FOREIGN KEY (`submit_id`) REFERENCES `submit`(id),
  FOREIGN KEY (`node_id`) REFERENCES `judge_node`(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='评测队列及历史';

CREATE TABLE `judge_case` (
  `submit_id` INT NOT NULL,
  `version_no` INT NOT NULL,
  `case_id` INT NOT NULL,
  `status` INT NOT NULL,
  `time_ms` INT,
  `memory_kb` INT,
  PRIMARY KEY(submit_id,version_no,case_id),
  FOREIGN KEY(submit_id,version_no) REFERENCES `judge_job`(submit_id,version_no),
  FOREIGN KEY (`case_id`) REFERENCES `test_case`(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='逐点结果';

CREATE TABLE `queue_control` (
  `id` INT PRIMARY KEY,
  `paused` BOOLEAN NOT NULL DEFAULT 0
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='队列开关';

CREATE TABLE `message` (
  `id` INT AUTO_INCREMENT PRIMARY KEY,
  `reciver` INT NOT NULL,
  `content` VARCHAR(200) NOT NULL,
  `recive_time` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  `sender` INT,
  `kind` VARCHAR(24) NOT NULL,
  `event_key` VARCHAR(96) NOT NULL,
  `target_id` INT,
  `read_at` DATETIME(3),
  `deleted_at` DATETIME(3),
  UNIQUE(reciver,kind,event_key),
  INDEX(reciver,deleted_at,read_at,recive_time),
  FOREIGN KEY (`reciver`) REFERENCES `user`(id),
  FOREIGN KEY (`sender`) REFERENCES `user`(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='收件箱';

-- MySQL 8.0.16+ enforces these constraints.
ALTER TABLE `user` ADD CHECK (`role` IN (0,1,2) AND `status` IN (0,1,2) AND failed_count >= 0);
ALTER TABLE student ADD CHECK (rating >= 0);
ALTER TABLE `group` ADD CHECK (capacity = 400);
ALTER TABLE group_apply ADD CHECK (state IN ('PENDING','APPROVED','REJECTED','CLOSED'));
ALTER TABLE membership ADD CHECK (left_at IS NULL OR left_at >= joined_at);
ALTER TABLE problem ADD CHECK (difficulty IN (1,2,3) AND time_ms > 0 AND memory_mb > 0
  AND pass_cnt BETWEEN 0 AND submit_cnt AND is_public IN (0,1));
ALTER TABLE test_case ADD CHECK (seq > 0 AND is_sample IN (0,1));
ALTER TABLE contest ADD CHECK (state IN ('DRAFT','PUBLISHED','CANCELLED','ARCHIVED')
  AND register_begin_time < register_end_time AND register_end_time <= contest_begin_time
  AND contest_begin_time < contest_end_time AND frozen_time >= 0
  AND frozen_time <= TIMESTAMPDIFF(MINUTE,contest_begin_time,contest_end_time)
  AND (rating_limit IS NULL OR rating_limit = 1600)
  AND ((is_public=0 AND group_id IS NOT NULL) OR (is_public=1 AND group_id IS NULL))
  AND ((is_rated=0 AND rated_by IS NULL AND rated_at IS NULL AND rating_limit IS NULL)
    OR (is_rated=1 AND rated_by IS NOT NULL AND rated_at IS NOT NULL)));
ALTER TABLE contest_lang ADD CHECK (lang IN (0,1,2));
ALTER TABLE `register` ADD CHECK (state IN ('INVITED','PENDING','APPROVED','REJECTED','INVALID'));
ALTER TABLE contest_problem ADD CHECK (id > 0 AND pass_cnt BETWEEN 0 AND submit_cnt);
ALTER TABLE submit ADD CHECK (lang IN (0,1,2) AND `status` BETWEEN 0 AND 8 AND is_public=0
  AND ((kind='PRACTICE' AND contest_id IS NULL) OR (kind IN ('CONTEST','MAKEUP') AND contest_id IS NOT NULL)));
ALTER TABLE judge_job ADD CHECK (`status` BETWEEN 0 AND 8 AND attempt >= 0);
ALTER TABLE judge_case ADD CHECK (`status` IN (0,1,2,3,4,5,8));
