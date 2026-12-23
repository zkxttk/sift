-- ====================== 用户表 ======================

CREATE TABLE `user` (
    id INT AUTO_INCREMENT PRIMARY KEY,
    `role` INT DEFAULT 0 NOT NULL COMMENT '0 -> 学生; 1 -> 教师; 2 -> 管理员',
    `name` VARCHAR(10) NOT NULL,
    nkname VARCHAR(10) NOT NULL,
    `profile` VARCHAR(100),
    pwd VARCHAR(20) NOT NULL,
    `status` INT DEFAULT 0 COMMENT "0 -> 正常; 1 -> 违规; 2 -> 封禁",
    CONSTRAINT chk_user_role CHECK (`role` IN (0, 1, 2)),
    CONSTRAINT chk_user_pwd CHECK (CHAR_LENGTH(pwd) >= 8 and CHAR_LENGTH(pwd) <= 20),
    CONSTRAINT chk_user_status CHECK (`status` IN (0, 1, 2))
);

GO;

CREATE TABLE teacher (
    user_id INT PRIMARY KEY,
    teacher_id VARCHAR(20) NOT NULL UNIQUE,
    school VARCHAR(20) NOT NULL,
    CONSTRAINT fk_teacher_user
        FOREIGN KEY (user_id) REFERENCES `user`(id)
);

GO;

CREATE TABLE admin (
    user_id INT PRIMARY KEY,
    CONSTRAINT fk_admin_user
        FOREIGN KEY (user_id) REFERENCES `user`(id)
);

-- ====================== 团队表 ======================
-- 注意：group 是 MySQL 保留字，必须加反引号。
-- 原 captain_id REFERENCES teacher(id) 无效，因为 teacher 没有 id 列。
-- 这里改为引用 teacher(user_id)。
-- 如果业务上 captain_id 存的是 teacher_id，则改为 REFERENCES teacher(teacher_id)。

CREATE TABLE `group` (
    id INT AUTO_INCREMENT PRIMARY KEY,
    captain_id INT,
    CONSTRAINT fk_group_captain
        FOREIGN KEY (captain_id) REFERENCES teacher(user_id)
);

GO;

CREATE TABLE student (
    user_id INT PRIMARY KEY,
    stu_id VARCHAR(10) NOT NULL UNIQUE,
    school VARCHAR(20) NOT NULL,
    rating INT,
    group_id INT NULL,
    CONSTRAINT chk_student_rating CHECK (rating >= 0),
    CONSTRAINT fk_student_user
        FOREIGN KEY (user_id) REFERENCES `user`(id),
    CONSTRAINT fk_student_group
        FOREIGN KEY (group_id) REFERENCES `group`(id)
);

GO;
-- ====================== 题目表 ======================

CREATE TABLE problem (
    id INT AUTO_INCREMENT PRIMARY KEY,
    creator INT,
    title VARCHAR(20) NOT NULL,
    desc_path VARCHAR(100),
    is_public BOOLEAN DEFAULT FALSE,
    submit_cnt INT,
    pass_cnt INT,
    test_code_path VARCHAR(100),
    CONSTRAINT chk_problem_submit_cnt CHECK (submit_cnt >= 0),
    CONSTRAINT chk_problem_pass_cnt CHECK (pass_cnt >= 0),
    CONSTRAINT fk_problem_creator
        FOREIGN KEY (creator) REFERENCES `user`(id)
);

GO;

CREATE TABLE algorithm (
    id INT AUTO_INCREMENT PRIMARY KEY,
    title VARCHAR(20) NOT NULL
);

GO;

CREATE TABLE label (
    problem_id INT NOT NULL,
    algorithm_id INT NOT NULL,
    PRIMARY KEY (problem_id, algorithm_id),
    CONSTRAINT fk_label_problem
        FOREIGN KEY (problem_id) REFERENCES problem(id),
    CONSTRAINT fk_label_algorithm
        FOREIGN KEY (algorithm_id) REFERENCES algorithm(id)
);

GO;

CREATE TABLE tutorial (
    id INT AUTO_INCREMENT PRIMARY KEY,
    problem_id INT,
    creator INT NOT NULL,
    tutorial_path VARCHAR(100),
    publish_time DATETIME NOT NULL,
    CONSTRAINT fk_tutorial_problem
        FOREIGN KEY (problem_id) REFERENCES problem(id),
    CONSTRAINT fk_tutorial_creator
        FOREIGN KEY (creator) REFERENCES `user`(id)
);

GO;
-- ====================== 比赛表 ======================

CREATE TABLE contest (
    id INT AUTO_INCREMENT PRIMARY KEY,
    title VARCHAR(20) NOT NULL,
    creator INT,
    desc_path VARCHAR(100) NOT NULL,
    is_public BOOLEAN DEFAULT FALSE,
    rating_limit INT,
    frozen_time INT,
    register_begin_time DATETIME NOT NULL,
    register_end_time DATETIME NOT NULL,
    contest_begin_time DATETIME NOT NULL,
    contest_end_time DATETIME NOT NULL,
    CONSTRAINT chk_contest_rating_limit CHECK (rating_limit >= 0),
    CONSTRAINT chk_contest_frozen_time CHECK (
        frozen_time >= 0
        AND TIMESTAMPDIFF(MINUTE, contest_begin_time, contest_end_time) >= frozen_time
    ),
    CONSTRAINT fk_contest_creator
        FOREIGN KEY (creator) REFERENCES `user`(id)
);

GO;

CREATE TABLE register (
    user_id INT,
    contest_id INT,
    rating_deta INT,
    CONSTRAINT fk_register_student
        FOREIGN KEY user_id REFERENCES student(user_id),
    CONSTRAINT fk_register_contest
        FOREIGN KEY contest_id REFERENCES contest(id),
    CONSTRAINT chk_rating_deta CHECK rating_deta >= 0,
    PRIMARY KEY (user_id, contest_id)
);

GO;

CREATE TABLE submit (
    id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT,
    problem_id INT,
    contest_id INT NULL COMMENT 'NULL 表示非比赛提交，正常练习',
    submit_time DATETIME DEFAULT CURRENT_TIMESTAMP,
    submit_code_path VARCHAR(100),
    lang INT COMMENT '0 c++, 1 java, 2 python ...',
    `status` INT COMMENT '0 ac, 1 wa, 2 tle, 3 mle, 4 re ...', -- 还有状态未确定，确定后应该添加约束
    is_public BOOLEAN DEFAULT FALSE,
    CONSTRAINT fk_submit_user
        FOREIGN KEY (user_id) REFERENCES `user`(id),
    CONSTRAINT fk_submit_problem
        FOREIGN KEY (problem_id) REFERENCES problem(id),
    CONSTRAINT fk_submit_contest
        FOREIGN KEY (contest_id) REFERENCES contest(id),
    CONSTRAINT chk_lang CHECK lang IN SET(0, 1, 2)
);

GO;

CREATE TABLE contest_problem (
    id INT NOT NULL COMMENT '顺序编号',
    title VARCHAR(20) NOT NULL COMMENT '在这场比赛中的名称，默认原题目名，由后端控制',
    contest_id INT NOT NULL,
    problem_id INT NOT NULL,
    submit_cnt INT,
    pass_cnt INT,
    PRIMARY KEY (contest_id, problem_id),
    UNIQUE KEY uk_contest_problem_order (contest_id, id),
    CONSTRAINT chk_cp_submit_cnt CHECK (submit_cnt >= 0),
    CONSTRAINT chk_cp_pass_cnt CHECK (pass_cnt >= 0),
    CONSTRAINT fk_cp_contest
        FOREIGN KEY (contest_id) REFERENCES contest(id),
    CONSTRAINT fk_cp_problem
        FOREIGN KEY (problem_id) REFERENCES problem(id)
);

GO;

-- 消息表

CREATE TABLE message (
    id INT AUTO_INCREMENT PRIMARY KEY,
    reciver INT NOT NULL,
    content VARCHAR(200) NOT NULL,
    recive_time DATETIME NOT NULL,
    CONSTRAINT fk_msg_user
        FOREIGN KEY message(reciver) REFERENCES `user`(id)
);
