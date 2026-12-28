#!/usr/bin/env bash
# Heartbeat: escreve uma linha a cada 10s (vai parar ao journal do systemd)
set -euo pipefail
echo "heartbeat a arrancar (PID $$, utilizador $(whoami))"
trap 'echo "recebi SIGTERM, a terminar com limpeza"; exit 0' TERM
while true; do
  echo "vivo: $(date '+%H:%M:%S') | load: $(cut -d' ' -f1 /proc/loadavg)"
  sleep 10 &
  wait $!
done
