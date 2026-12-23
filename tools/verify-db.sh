#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
umask 077
dir=$(mktemp -d /tmp/sift-db.XXXXXXXXXX)
echo "$dir"
mysqld --no-defaults --initialize-insecure --datadir="$dir/data" --log-error="$dir/log"
mysqld --no-defaults --datadir="$dir/data" --socket="$dir/mysql.sock" --pid-file="$dir/mysql.pid" --log-error="$dir/log" --skip-networking --mysqlx=OFF --daemonize
sql(){ mysql --no-defaults -uroot -S "$dir/mysql.sock" "$@"; }
cleanup(){
 sql -e shutdown || return
 if [[ $dir == /tmp/sift-db.* && -d $dir/data && ! -L $dir ]];then
   while [[ -e $dir/mysql.pid ]];do sleep .2;done
   find "$dir" -depth -delete
 fi
}
trap cleanup EXIT
sql -e 'select version(); create database `sift-database-gpt` character set utf8mb4'
for path in db/0*.sql; do
  output=$(sql sift-database-gpt < "$path")
  echo "$output"
  if grep -q FAIL <<< "$output";then exit 1;fi
done
objects=$(sql -BN sift-database-gpt -e "SELECT
 (SELECT COUNT(*) FROM information_schema.views WHERE table_schema=database()),
 (SELECT COUNT(*) FROM information_schema.routines WHERE routine_schema=database()),
 (SELECT COUNT(*) FROM information_schema.triggers WHERE trigger_schema=database())")
[[ $objects == $'17\t17\t9' ]]
echo 'PASS: 17 views, 17 procedures, 9 triggers'
reject(){
  if sql sift-database-gpt -e "START TRANSACTION; $1; ROLLBACK" 2>"$dir/error";then echo "Unexpected SQL success";exit 1;fi
  grep -Eq "ERROR (${2:-3819|1062|1452}) " "$dir/error" || { cat "$dir/error";exit 1; }
}
base="INSERT INTO user(id,name,nkname,username,pwd) VALUES (701,'A','A','A','!'),(702,'B','B','B','!'); INSERT INTO teacher VALUES(701,'T','S'); INSERT INTO student(user_id,school,stu_id) VALUES(702,'S','U')"
reject "$base; UPDATE user SET role=3 WHERE id=701"
reject "$base; INSERT INTO \`group\`(captain_id,name,capacity) VALUES(701,'g',401)"
reject "$base; INSERT INTO \`group\`(id,captain_id,name) VALUES(701,701,'g'),(702,701,'h');INSERT INTO membership(group_id,user_id) VALUES(701,702),(702,702)"
base="$base; INSERT INTO problem(id,creator,title,desc_path,difficulty) VALUES(701,701,'A','a',1)"
reject "$base; INSERT INTO submit(user_id,problem_id,submit_code_path,lang,request_id) VALUES(702,701,'a',3,uuid())"
reject "$base; INSERT INTO contest(id,title,creator,desc_path,is_public,register_begin_time,register_end_time,contest_begin_time,contest_end_time) VALUES(701,'t',701,'d',1,'2026-01-01','2026-01-02','2026-01-03','2026-01-04'); INSERT INTO contest_problem(id,title,contest_id,problem_id) VALUES(1,'A',701,701); INSERT INTO contest_lang VALUES(701,1); INSERT INTO submit(user_id,problem_id,contest_id,submit_code_path,lang,request_id,kind) VALUES(702,701,701,'a',1,uuid(),'CONTEST')"
reject "$base; INSERT INTO submit(user_id,problem_id,submit_code_path,lang,request_id) VALUES(702,701,'a',1,uuid()); UPDATE problem SET difficulty=2 WHERE id=701" 1644
echo 'PASS: editing an already used problem is rejected by its trigger'
echo 'PASS: invalid role, capacity, membership, language and unregistered submission rejected'
sql sift-database-gpt -e "select table_type,count(*) from information_schema.tables where table_schema=database() group by table_type; select count(*) from information_schema.table_constraints where constraint_schema=database() and constraint_type='CHECK'"

# Two simultaneous leases. Keep the first transaction open until session B has claimed.
sql sift-database-gpt -e "$base;
 INSERT INTO judge_node(node_name) VALUES ('A'),('B');
 INSERT INTO submit(user_id,problem_id,submit_code_path,lang,request_id)
 VALUES(702,701,'first',1,uuid()),(702,701,'second',1,uuid())"
coproc CLAIM { sql -BN --unbuffered sift-database-gpt; }
pid=$CLAIM_PID
printf "START TRANSACTION; CALL sp_claim_judge_job('A');\n" >&"${CLAIM[1]}"
read -r -t 10 first _ <&"${CLAIM[0]}"
second=$(sql -BN sift-database-gpt -e "SET innodb_lock_wait_timeout=3; START TRANSACTION; CALL sp_claim_judge_job('B'); COMMIT")
printf 'COMMIT;\nquit\n' >&"${CLAIM[1]}"
wait "$pid"
[[ -n "$first" && -n "$second" && "$first" != "${second%%$'\t'*}" ]]
[[ $(sql -BN sift-database-gpt -e "SELECT COUNT(DISTINCT node_id) FROM judge_job WHERE status=7") == 2 ]]
echo 'PASS: concurrent workers hold different jobs'
