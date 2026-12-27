#!/bin/sh
set -eu
# Run only against a disposable local Docker daemon.
image=health-demo:local
docker build -t "$image" .
id=$(docker run -d -p 127.0.0.1::8080 "$image")
trap 'docker rm -f "$id" >/dev/null' EXIT
port=$(docker port "$id" 8080/tcp | head -n1 | cut -d: -f2)
for i in 1 2 3 4 5 6 7 8 9 10; do
  if curl -fsS "http://127.0.0.1:$port/healthz" >/dev/null; then
    curl -fsS "http://127.0.0.1:$port/readyz"
    exit 0
  fi
  sleep 1
done
docker logs "$id"
exit 1
