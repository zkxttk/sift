#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/.."
umask 077
mkdir -p .test-run
unset SIFT_SEED_SAMPLE
python_bin=${SIFT_TEST_PYTHON:-python3}
"$python_bin" -c "import requests"
dir=$(mktemp -d /tmp/sift-test.XXXXXXXXXX)
export DB_USER=sift DB_PASSWORD=$(openssl rand -hex 24) SIFT_ADMIN_PASSWORD=Aa$(openssl rand -hex 8) SIFT_STORAGE="$dir/store" SIFT_SECURE=false SERVER_ADDRESS=127.0.0.1 SERVER_PORT=18089 SERVER_SHUTDOWN=immediate JUDGE_VERIFIED=false
export DB_URL="jdbc:mysql://127.0.0.1:33319/sift-database-gpt?connectionTimeZone=UTC&forceConnectionTimeZoneToSession=true&allowPublicKeyRetrieval=true&sslMode=DISABLED"
mysqld --no-defaults --initialize-insecure --datadir="$dir/data" --log-error="$dir/log"
sql(){ mysql --no-defaults -uroot -S "$dir/mysql.sock" "$@"; }
start(){ mysqld --no-defaults --datadir="$dir/data" --socket="$dir/mysql.sock" --pid-file="$dir/pid" --log-error="$dir/log" --mysqlx=OFF --daemonize "$@"; }
start --skip-networking
export MYSQL_PWD=$(openssl rand -hex 24)
MYSQL_PWD="" mysql --no-defaults -uroot -S "$dir/mysql.sock" -e "alter user 'root'@'localhost' identified by '$MYSQL_PWD';create user 'sift'@'127.0.0.1' identified by '$DB_PASSWORD';grant select,insert,update,delete,execute on \`sift-database-gpt\`.* to 'sift'@'127.0.0.1';"
cleanup(){
 if [[ -n ${app:-} ]];then kill "$app" || true;wait "$app" || true;fi
 sql -e shutdown || return
 if [[ $dir == /tmp/sift-test.* && -d $dir/data && ! -L $dir ]];then
   while [[ -e $dir/pid ]];do sleep .2;done
   find "$dir" -depth -delete
 fi
}
trap cleanup EXIT
(cd db && sql < init.sql)
sql -e shutdown
while [[ -e $dir/pid ]]; do sleep .2; done
start --bind-address=127.0.0.1 --port=33319
java -jar backend/target/sift-server-1.0.jar > .test-run/app.log 2>&1 &
app=$!
for i in {1..60}; do if grep -q 'Started Sift' .test-run/app.log;then break;fi; kill -0 "$app" || exit 1; sleep 1;done
sleep 2
"$python_bin" tools/test-api.py "$dir/mysql.sock"
if [[ -n ${SIFT_BROWSER_TEST:-} ]];then node "$SIFT_BROWSER_TEST";fi
kill "$app"
wait "$app" || true
app=
"$python_bin" tools/test-worker.py "$dir/mysql.sock"
