#!/usr/bin/env bash
set -euo pipefail
# Dedicated kind cluster and temporary state; no active kubectl context is used.
name="terraform-lab-$$"
work=$(mktemp -d)
cfg="$work/kubeconfig"
cleanup() {
  kind delete cluster --name "$name" >/dev/null 2>&1 || true
  rm -rf "$work"
}
trap cleanup EXIT
kind create cluster --name "$name" --kubeconfig "$cfg" --wait 120s
docker build -t health-demo:local .
kind load docker-image health-demo:local --name "$name"
cp terraform/main.tf "$work/main.tf"
export TF_IN_AUTOMATION=1 TF_VAR_kubeconfig="$cfg" TF_VAR_context="kind-$name"
terraform -chdir="$work" init -input=false
terraform -chdir="$work" apply -input=false -auto-approve
k() { kubectl --kubeconfig "$cfg" -n platform-demo "$@"; }
k rollout status deployment/health-demo --timeout=180s
k exec deployment/health-demo -- python -c 'import urllib.request; assert urllib.request.urlopen("http://health-demo:8080/readyz",timeout=5).status==200'
terraform -chdir="$work" destroy -input=false -auto-approve
test "$(kubectl --kubeconfig "$cfg" get namespace platform-demo --ignore-not-found -o name)" = ""
