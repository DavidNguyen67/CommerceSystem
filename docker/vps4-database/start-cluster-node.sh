#!/bin/sh
set -eu

# Các volume Redis cũ có thể chứa nodes.conf hoặc AOF thuộc root.
if [ "$(stat -c %u /data)" -eq 0 ]; then
  chown -R redis:redis /data
fi

exec docker-entrypoint.sh redis-server \
  --bind "$DB_BIND_IP" --port "$REDIS_PORT" \
  --protected-mode yes --requirepass "$REDIS_PASSWORD" --masterauth "$REDIS_PASSWORD" \
  --cluster-enabled yes --cluster-config-file nodes.conf --cluster-node-timeout 5000 \
  --cluster-announce-ip "$DB_BIND_IP" --cluster-announce-port "$REDIS_PORT" \
  --cluster-announce-bus-port "$((REDIS_PORT + 10000))" \
  --appendonly yes --maxmemory 128mb --maxmemory-policy noeviction
