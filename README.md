# Production Platform Engineering Lab

**[Engineering handbook: beginner to expert, architecture diagrams, runbooks and interview guide](docs/engineering-handbook.md)**

AI-assisted delivery and reliability lab using a non-root Python HTTP service, Docker, Kubernetes and Terraform. Not a production deployment.

```sh
python3 -m unittest discover -v
sh scripts/smoke.sh
bash scripts/kind-smoke.sh
```

The app separates readiness from liveness. The disposable Kubernetes experiment exercises deployment, an unsuccessful readiness rollout and recovery. Explicit kubeconfig isolation prevents modification of the active cluster.

## Verified evidence

- [Docker build and smoke test](https://github.com/Mohan-Koruprolu/production-platform-engineering/actions/runs/52084982529): passed.
- [Kubernetes deployment and readiness recovery](https://github.com/Mohan-Koruprolu/production-platform-engineering/actions/runs/52084982523): passed.
- [Terraform static validation](https://github.com/Mohan-Koruprolu/production-platform-engineering/actions/runs/52084982588): passed.

The [Terraform disposable deployment workflow](https://github.com/Mohan-Koruprolu/production-platform-engineering/actions/workflows/terraform-live.yml) exercises apply, service readiness and destroy with temporary local state. The [apply/destroy run](https://github.com/Mohan-Koruprolu/production-platform-engineering/actions/runs/52087629603) passed, including service readiness and namespace cleanup. No cloud infrastructure or production SLO is claimed.

[Deployment notes](docs/deployment.md) · [CI](https://github.com/Mohan-Koruprolu/production-platform-engineering/actions)
