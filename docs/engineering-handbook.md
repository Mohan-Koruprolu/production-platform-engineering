# Production Platform Engineering | Engineering handbook

[Repository](../README.md) · [Deployment notes](deployment.md) · [CI](https://github.com/Mohan-Koruprolu/production-platform-engineering/actions)

**Purpose:** demonstrate reproducible container delivery, application health semantics, Kubernetes rollout failure/recovery and declarative infrastructure management. AI-assisted reliability lab, not a production deployment or cloud provisioning system.

## 1. Beginner: what is a platform?

A platform makes deploying and operating applications repeatable. A container image packages an application and runtime; a container is a running instance. Kubernetes reconciles declared resources against observed state. A Deployment manages ReplicaSets and Pods; a Service supplies stable access to selected ready workloads. Infrastructure as code expresses desired infrastructure in files that can be reviewed, versioned and applied consistently.

Liveness asks whether a process should be restarted. Readiness asks whether it should receive traffic. A running process can be unready, for instance when a dependency is unavailable. A liveness check that depends on every remote service can trigger cascading restarts. This lab explicitly separates those two signals.

| Level | Competency |
|---|---|
| Beginner | HTTP, process, container image, Pod and Service |
| Intermediate | Build locally, deploy to kind, observe rollout and readiness |
| Advanced | Understand Terraform provider/state, isolation, CI and failure verification |
| Expert | Explain rollback, security, idempotency, SLOs, operational and production gaps |

## 2. Architecture and repository map

```mermaid
flowchart TB
    DEV["Developer / GitHub Actions"] --> APP["app.py"]
    APP --> UT["Python regression tests"]
    APP --> IMG["Dockerfile: Python image, non-root UID"]
    IMG --> LO["Docker loopback smoke test"]
    IMG --> KIND["Image loaded into disposable kind cluster"]
    K8S["k8s/deployment.yaml"] --> API["Kubernetes API"]
    TF["terraform/main.tf: separate deployment path"] --> API
    KIND --> POD["Deployment: two application replicas"]
    API --> POD
    API --> SVC["ClusterIP Service"]
    SVC --> POD
    KUBE["Kubelet probes"] --> POD
    POD --> KUBE
    UT --> E["CI results"]
    LO --> E
    API --> E
```

The manifest and Terraform paths are separate experiments, not two simultaneous owners of the same resources. Terraform targets a platform-demo namespace; the raw manifest runs in the dedicated cluster's current/default namespace. CI creates disposable clusters and supplies a private kubeconfig rather than using a user's active context.

| File | Responsibility |
|---|---|
| app.py | Threaded HTTP handler; healthz/readyz; BIND_HOST and READY environment |
| Dockerfile | Python 3.12 slim image, app copy, non-root UID/GID 10001, port 8080 |
| k8s/deployment.yaml | Two replicas, Service, probes, resource requests/limits, security context |
| scripts/smoke.sh | Build image, run on ephemeral loopback port, assert health/readiness, cleanup |
| scripts/kind-smoke.sh | Disposable cluster, deploy, test failed readiness rollout and recovery |
| terraform/main.tf | Kubernetes provider, namespace, Deployment, Service |
| scripts/terraform-lab.sh | Isolated state/kubeconfig, apply, HTTP readiness, destroy |
| .github/workflows | Unit, Docker, Kubernetes, Terraform validation and disposable deployment |

## 3. Intermediate: application and container

### HTTP contract

| Request | Response |
|---|---|
| GET /healthz | 200 with JSON ok=true |
| GET /readyz with READY=1 or unset | 200, ok=true |
| GET /readyz with READY other than 1 | 503, ok=false |
| Unknown GET path | 404 |

BIND_HOST defaults to 127.0.0.1 for local execution. The container sets 0.0.0.0 so Pod network probes can reach it; publishing host ports is a separate decision. The container runs as UID 10001, not root. This is a simple demonstration server, not a hardened application stack.

```bash
python3 app.py
# From another shell:
curl -i http://127.0.0.1:8080/healthz
curl -i http://127.0.0.1:8080/readyz
# Stop the server; restart as READY=0 python3 app.py
python3 -m unittest discover -v
sh scripts/smoke.sh
```

The smoke script builds a local image, uses an ephemeral host port bound to loopback, waits for health and checks readiness. EXIT trap removes the container. [Passed Docker run](https://github.com/Mohan-Koruprolu/production-platform-engineering/actions/runs/52084982529).

### Kubernetes request and probe flow

```mermaid
flowchart LR
    C["Client inside cluster"] --> S["Service health-demo:8080"]
    S --> D["Service data plane"]
    D --> A["Ready Pod A:8080"]
    D --> B["Ready Pod B:8080"]
    K["Kubelet"] --> A
    K --> B
    A --> H["healthz: liveness"]
    A --> R["readyz: readiness"]
    B --> H
    B --> R
    R -. "Readiness updates endpoint selection" .-> D
```

Manifest resource requests: CPU 50m and memory 32Mi per Pod; limits CPU 200m, memory 128Mi. Requests inform scheduling; CPU limits can throttle and memory limits can lead to OOM termination. Limits are not reserved capacity. Security context enforces non-root execution, disallows privilege escalation and drops Linux capabilities. The image uses imagePullPolicy Never because it is built and loaded into kind locally. A missing image causes deployment failure.

### Disposable rollout experiment

```mermaid
sequenceDiagram
    actor O as Operator
    participant K as kind cluster
    participant D as Deployment
    participant P as Pods
    O->>K: Create cluster with isolated kubeconfig
    O->>K: Load local Docker image
    O->>D: Apply manifest and wait for rollout
    D->>P: Start two ready replicas
    O->>P: HTTP request through Service
    O->>D: Set READY=0
    D->>P: Create new revision, readiness fails
    O->>D: Rollout deadline expires
    O->>D: Set READY=1
    D->>P: Ready revision replaces failed revision
    O->>P: Verify Service response
    O->>K: Delete disposable cluster
```

Run bash scripts/kind-smoke.sh with Docker, kind and kubectl installed. [Actual rollout and recovery workflow](https://github.com/Mohan-Koruprolu/production-platform-engineering/actions/runs/52084982523) passed. The failed rollout is expected when READY=0; Kubernetes may retain ready replicas from the previous revision because of rolling-update policy. This experiment does not claim the Service becomes entirely unavailable. It shows rollout safety and recovery, not zero downtime measured under load. The correction sets READY back to 1; it is not a tested kubectl rollout undo operation.

## 4. Advanced: Terraform lifecycle

Terraform configuration declares a Kubernetes provider using explicit kubeconfig and context variables. It creates namespace platform-demo, a Deployment manifest and a Service. Namespace references express dependencies. Terraform state records resource identity and observed attributes so later operations can compare desired configuration with actual infrastructure.

```mermaid
flowchart TD
    C["HCL configuration + variables"] --> I["init: provider dependency installation"]
    I --> V["validate: static checks"]
    V --> P["plan: compare config, state, remote objects"]
    S[("Terraform state")] --> P
    A["Kubernetes API"] --> P
    P --> X["apply: reconcile resources"]
    X --> A
    X --> S
    A --> H["Rollout + Service readiness check"]
    H --> D["destroy: remove managed resources"]
    D --> Z["Verify namespace removed; cleanup"]
```

Static validation cannot prove Kubernetes availability, permissions or correct runtime behavior. The real script creates a separate kind cluster, loads the image, copies configuration into a temporary directory, sets explicit TF_VAR_kubeconfig and TF_VAR_context, applies, verifies HTTP readiness, destroys and verifies namespace removal. Automated approval is used only inside this isolated disposable lab. No cloud account or billing is involved.

- [Static validation passed](https://github.com/Mohan-Koruprolu/production-platform-engineering/actions/runs/52084982588).
- [Apply/destroy and readiness passed](https://github.com/Mohan-Koruprolu/production-platform-engineering/actions/runs/52087629603).

Do not commit state, credentials, plan outputs or real kubeconfig. State may contain sensitive data even when not explicitly marked sensitive. For shared environments, use approved encrypted remote state, access controls, locking, plan review and separate credentials. The lab uses local temporary state; it does not implement that production setup.

## 5. CI/CD and evidence

```mermaid
flowchart LR
    G["Push or manual trigger"] --> U["Python unit tests"]
    G --> C["Container build and smoke"]
    G --> K["Kubernetes rollout lab"]
    G --> T["Terraform validate"]
    G --> L["Selected changes: isolated Terraform apply/destroy"]
    U --> R["Run conclusion and logs"]
    C --> R
    K --> R
    T --> R
    L --> R
```

These workflows are independent, not a strict gated promotion pipeline. A passed test is evidence for that run/commit and environment. It is not a release to production. There is no registry promotion, secret manager, vulnerability scanning, GitOps reconciliation or approval gate implemented.

### Troubleshooting runbook

| Symptom | Inspect | Interpretation |
|---|---|---|
| Connection refused locally | ss -lnt, BIND_HOST, port | No listening path or rejection |
| ImagePull / ErrImageNeverPull | kubectl describe pod, image name and kind load | Missing local image |
| Running but not Ready | kubectl describe pod, readiness response, READY env | Not eligible for normal Service routing |
| CrashLoopBackOff | kubectl logs --previous, events, exit code | Repeated process failure/restarts |
| Rollout timeout | ReplicaSet revisions, Pod events, probe result | New revision not available by deadline |
| Terraform validation passes but apply fails | Explicit context, provider/API permissions, state | Static validity not runtime correctness |
| Destroy incomplete | State, namespace finalizers, cleanup logs | Do not delete unrelated resources |

Always verify context and namespace. Inspect before mutating. Use the repo's disposable scripts rather than targeting a shared cluster.

## 6. Expert: defend architecture and trade-offs

- Why separate readiness/liveness? A temporarily unready service may recover without restart; keep it out of normal traffic rather than killing it.
- Why declare requests and limits? Schedule using expected resources; bound abuse, while acknowledging throttling/OOM effects. Tune from load evidence, not arbitrary defaults.
- Why use a non-root image? Reduce privilege if an application is compromised; it does not replace network policy, secure base image or dependency review.
- How do Terraform and Kubernetes reconciliation differ? Terraform plans/applies at execution time using state; Kubernetes controllers continuously reconcile declared resources.
- What is idempotency? Reapplying unchanged desired resources should not create uncontrolled duplicates; verify a second plan and drift behavior rather than assuming.
- What is missing for production? TLS/ingress, identity/RBAC, secure secrets, persistent state, image digest pinning, scaling/PDBs, metrics, alerting, backups, audit, load tests and rollout promotion. An SLO would define target and measurement window for availability/latency with an error budget; none is measured here.
- How would you test a safe rollback? Pin two images, inject a failure in the new revision, measure client success and latency while rolling out, restore prior revision and verify both data and service. That is a proposed extension.

### Interview demo

Show 200 liveness with 503 readiness, draw Service-to-Pod flow, open the failed-readiness/recovered rollout log, explain Terraform state and the verified destroy. Discuss how to prevent accidentally applying to production.

### References

- [Kubernetes probes](https://kubernetes.io/docs/concepts/configuration/liveness-readiness-startup-probes/)
- [Deployments](https://kubernetes.io/docs/concepts/workloads/controllers/deployment/)
- [Resource management](https://kubernetes.io/docs/concepts/configuration/manage-resources-containers/)
- [Terraform state](https://developer.hashicorp.com/terraform/language/state)
- [Dockerfile reference](https://docs.docker.com/reference/dockerfile/)
