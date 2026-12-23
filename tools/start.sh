#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
umask 077
bash tools/dev-db.sh
source .test-run/mysql/db.env
if [[ ! -f backend/target/sift-server-1.0.jar || ! -f frontend/dist/index.html || ${1:-} == build ]];then
  (cd frontend && npm ci && npm run build)
  (cd backend && mvn package)
fi
if [[ $(mysql --defaults-file="$PWD/.test-run/mysql/root.cnf" -N sift-database-gpt -e 'select count(*) from admin') == 0 ]];then
  if [[ -z ${SIFT_ADMIN_PASSWORD:-} ]];then
    export SIFT_ADMIN_PASSWORD="Aa$(openssl rand -hex 9)"
    printf '%s\n' "$SIFT_ADMIN_PASSWORD" > .test-run/mysql/admin.initial
    echo "初始管理员 admin 的随机密码保存在 .test-run/mysql/admin.initial，请首次登录后改密并移除该文件。"
  fi
  export SIFT_SEED_SAMPLE=true
fi
echo "http://127.0.0.1:$SERVER_PORT"
exec java -Djava.net.preferIPv4Stack=true -jar backend/target/sift-server-1.0.jar
