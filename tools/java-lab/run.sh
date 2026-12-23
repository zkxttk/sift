#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

docker run --rm -i \
  --network none --memory 512m --cpus 1 --pids-limit 64 \
  --user 65534:65534 --cap-drop ALL --security-opt no-new-privileges \
  --read-only --tmpfs /tmp:rw,nosuid,nodev,size=64m,mode=1777 \
  --mount "type=bind,src=$PWD/Main.java,dst=/Main.java,readonly" \
  mcr.microsoft.com/openjdk/jdk:21-ubuntu \
  sh -c 'javac -J-Xmx192m -proc:none -d /tmp /Main.java && java -Xmx128m -cp /tmp Main'
