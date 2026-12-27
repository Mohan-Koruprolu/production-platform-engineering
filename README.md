# Production Platform Engineering Lab

AI-assisted deployment and reliability exercises for a minimal Python HTTP service. This is a lab, not production infrastructure.

```sh
python3 app.py
python3 -m unittest discover -v
sh scripts/smoke.sh
```

The service exposes /healthz and /readyz; READY=0 makes readiness fail while liveness remains healthy. The Docker image runs as a non-root user.

## Kubernetes and Terraform

Run `bash scripts/kind-smoke.sh` with Docker, kind and kubectl available. It creates a disposable cluster, deploys the image, tests readiness failure and restores readiness.

Terraform configuration under terraform/ targets an explicitly supplied kubeconfig and context. Run terraform init -backend=false and terraform validate in that directory for static validation. Actual apply/destroy must be restricted to a disposable cluster; the image needs to be loaded first. Do not commit state or credentials.

[CI](https://github.com/Mohan-Koruprolu/production-platform-engineering/actions) includes Python, Docker, Terraform validation and Kubernetes workflows. Static validation is not cloud provisioning; real Terraform apply is unverified.
