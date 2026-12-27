# Local deployment verification

```sh
sh scripts/smoke.sh
docker build -t health-demo:local .
kind load docker-image health-demo:local
kubectl apply -f k8s/deployment.yaml
kubectl rollout status deployment/health-demo --timeout=120s
```

Use a disposable kind cluster and explicitly verify the kubectl context. Check service connectivity with kubectl port-forward service/health-demo 8080:8080 and curl localhost:8080/readyz from a separate terminal. In the lab, set READY=0 on the deployment and observe readiness behavior; restore READY=1 afterward. Record observed output and cleanup. Docker and Kubernetes validation are pending; Python CI alone cannot establish deployment correctness.
