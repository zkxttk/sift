#!/usr/bin/env bash
# Upgrade only the project's private, stopped WSL instance. Never start it on TCP here.
set -euo pipefail
umask 077
cd "$(dirname "$0")/.."
root="$PWD/.test-run/mysql"
# Refuse an accidental server downgrade when the WSL shell changes environments.
if [[ -f $root/data/mysql_upgrade_history ]]; then
  series=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["upgrade_history"][-1]["version"].rsplit(".",1)[0])' "$root/data/mysql_upgrade_history")
  if [[ $(mysqld --no-defaults --version) != *"Ver $series."* ]]; then
    echo "开发库需要 MySQL $series，请先切换至匹配的环境。"
    exit 1
  fi
fi
db=sift-database-gpt
[[ -f $root/root.cnf && -d $root/data && ! -L $root/data ]] || { echo '找不到已有的本地开发库'; exit 1; }
client=(mysql --defaults-file="$root/root.cnf" --socket="$root/mysql.sock" --protocol=socket)
if "${client[@]}" -e 'select 1' &>/dev/null; then
  echo '请先停止旧应用和开发库，再离线升级。'
  exit 1
fi
mysqld --no-defaults --datadir="$root/data" --socket="$root/mysql.sock" --pid-file="$root/pid" \
  --log-error="$root/mysql.log" --mysqlx=OFF --skip-networking --daemonize
trap '"${client[@]}" -e shutdown' EXIT
counts(){
  "${client[@]}" -BN "$db" -e "SELECT
  (SELECT COUNT(*) FROM information_schema.tables WHERE table_schema=DATABASE() AND table_type='BASE TABLE'),
  (SELECT COUNT(*) FROM information_schema.views WHERE table_schema=DATABASE()),
  (SELECT COUNT(*) FROM information_schema.routines WHERE routine_schema=DATABASE()),
  (SELECT COUNT(*) FROM information_schema.triggers WHERE trigger_schema=DATABASE())"
}
before=$(counts)
echo "tables views routines triggers: $before"
if [[ $before == $'24\t17\t17\t9' ]]; then echo '已完成升级'; exit 0; fi
[[ $before == $'24\t7\t0\t0' ]] || { echo '不是原版数据库，未执行升级'; exit 1; }
backup=$(mktemp "$root/before-routines.XXXXXXXX.sql")
mysqldump --defaults-file="$root/root.cnf" --socket="$root/mysql.sock" --protocol=socket \
  --single-transaction --routines --triggers --databases "$db" > "$backup"
[[ -s $backup ]]
echo "SQL backup: $backup"
(cd db && "${client[@]}" "$db" < upgrade.sql)
"${client[@]}" "$db" -e "GRANT EXECUTE ON \`sift-database-gpt\`.* TO 'sift'@'127.0.0.1'"
after=$(counts)
echo "tables views routines triggers: $after"
[[ $after == $'24\t17\t17\t9' ]]
