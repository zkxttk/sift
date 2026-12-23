#!/usr/bin/env bash
# Local WSL only. This instance never opens the system data directory.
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
mkdir -p "$root"
client=(mysql --no-defaults -S "$root/mysql.sock" -uroot)
if [[ -f $root/root.cnf ]];then client=(mysql --defaults-file="$root/root.cnf");fi
if [[ ${1:-} == stop ]]; then "${client[@]}" -e shutdown; exit; fi
if [[ ! -d $root/data ]]; then
  mysqld --no-defaults --initialize-insecure --datadir="$root/data" --log-error="$root/mysql.log"
  echo "export DB_PASSWORD=$(openssl rand -hex 24)" > "$root/db.env"
  echo "export DB_USER=sift" >> "$root/db.env"
  echo "export DB_URL='jdbc:mysql://127.0.0.1:33316/sift-database-gpt?connectionTimeZone=UTC&forceConnectionTimeZoneToSession=true&allowPublicKeyRetrieval=true&sslMode=DISABLED'" >> "$root/db.env"
  echo 'export SIFT_SECURE=false SERVER_ADDRESS=127.0.0.1 SERVER_PORT=18081' >> "$root/db.env"
  echo "export SIFT_STORAGE='$root/storage'" >> "$root/db.env"
fi
if ! "${client[@]}" -e 'select 1' &>/dev/null; then
  mysqld --no-defaults --datadir="$root/data" --socket="$root/mysql.sock" --pid-file="$root/pid" --log-error="$root/mysql.log" --mysqlx=OFF --skip-networking --daemonize
  source "$root/db.env"
  if [[ ! -f $root/root.cnf ]];then
    pass=$(openssl rand -hex 32)
    "${client[@]}" -e "alter user 'root'@'localhost' identified by '$pass'"
    printf '[client]\nuser=root\nsocket=%s/mysql.sock\npassword=%s\n' "$root" "$pass" > "$root/root.cnf"
    client=(mysql --defaults-file="$root/root.cnf")
  fi
  "${client[@]}" -e "create user if not exists 'sift'@'127.0.0.1' identified by '$DB_PASSWORD';"
  if ! "${client[@]}" sift-database-gpt -e 'select 1' &>/dev/null; then
    (cd db && "${client[@]}" <init.sql)
  fi
  "${client[@]}" -e 'grant select,insert,update,delete,execute on `sift-database-gpt`.* to "sift"@"127.0.0.1"; shutdown'
  while [[ -e $root/pid ]];do sleep .2;done
  mysqld --no-defaults --datadir="$root/data" --socket="$root/mysql.sock" --pid-file="$root/pid" --log-error="$root/mysql.log" --mysqlx=OFF --bind-address=127.0.0.1 --port=33316 --daemonize
fi
"${client[@]}" sift-database-gpt -e 'select database(),count(*) from information_schema.tables where table_schema=database()'
