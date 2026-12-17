#!/bin/sh
set -eu

case "$#:${1-}" in
  0:) ;;
  1:--DB_BIND_IP=*) DB_BIND_IP=${1#*=} ;;
  *) echo "Usage: $0 [--DB_BIND_IP=IP]" >&2; exit 2 ;;
esac
: "${DB_BIND_IP:?Set DB_BIND_IP or pass --DB_BIND_IP=IP}"

count_empty=0
for port in 7001 7002 7003; do
  info=$(redis-cli --raw -h "$DB_BIND_IP" -p "$port" CLUSTER INFO | tr -d '\r')
  if printf '%s\n' "$info" | grep -qx 'cluster_slots_assigned:0' &&
     printf '%s\n' "$info" | grep -qx 'cluster_known_nodes:1'; then
    count_empty=$((count_empty + 1))
  fi
done

if [ "$count_empty" -eq 3 ]; then
  redis-cli --cluster create "$DB_BIND_IP:7001" "$DB_BIND_IP:7002" \
    "$DB_BIND_IP:7003" --cluster-replicas 0 --cluster-yes
fi

for port in 7001 7002 7003; do
  retry=0
  until redis-cli --raw -h "$DB_BIND_IP" -p "$port" CLUSTER INFO |
    tr -d '\r' | grep -qx 'cluster_state:ok'; do
    retry=$((retry + 1))
    if [ "$retry" -ge 20 ]; then
      echo "Redis Cluster on port $port is unhealthy. Inspect existing cluster state." >&2
      exit 1
    fi
    sleep 2
  done
done
redis-cli --cluster check "$DB_BIND_IP:7001"
