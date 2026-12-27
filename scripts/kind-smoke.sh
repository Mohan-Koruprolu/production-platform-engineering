#!/usr/bin/env bash
set -euo pipefail
name="platform-lab-$$"
cfg=$(mktemp)
cleanup() { kind delete cluster --name "$name" >/dev/null 2>&1 || true; rm -f "$cfg"; }
trap cleanup EXIT
kind create cluster --name "$name" --kubeconfig "$cfg" --wait 120s
docker build -t health-demo:local .
kind load docker-image health-demo:local --name "$name"
k() { kubectl --kubeconfig "$cfg" "$@"; }
k apply -f k8s/deployment.yaml
k rollout status deployment/health-demo --timeout=180s
k exec deployment/health-demo -- python -c 'import urllib.request; print(urllib.request.urlopen("http://health-demo:8080/readyz",timeout=5).read().decode())'
k set env deployment/health-demo READY=0
# Keep a separate deadline: the new rollout is expected to remain unready.
if k rollout status deployment/health-demo --timeout=30s; then
  echo "Unexpected successful rollout with READY=0" >&2
  exit 1
fi
k set env deployment/health-demo READY=1
k rollout status deployment/health-demo --timeout=180s
k exec deployment/health-demo -- python -c 'import urllib.request; print(urllib.request.urlopen("http://health-demo:8080/readyz",timeout=5).read().decode())'
