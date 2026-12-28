# GCP Platform Engineering Portfolio

A production-grade cloud infrastructure portfolio demonstrating hands-on experience designing, deploying, troubleshooting, and operating multi-service applications on Google Cloud Platform.

This project is independently recreated from real production infrastructure experience. It is not a tutorial or a copy of any client codebase.

---

## What This Portfolio Demonstrates

| Skill | Implementation |
|---|---|
| Infrastructure as Code | Terraform with reusable modules, remote state, dev/prod environments |
| Container Orchestration | GKE Autopilot with Workload Identity, Kustomize overlays, HPA |
| GitOps | ArgoCD App-of-Apps pattern, environment promotion via Git |
| CI/CD | GitLab CI — validate → build → push → deploy pipeline |
| Security | Cloud Armor WAF (OWASP Top 10), least-privilege IAM, ESO secret management |
| Observability | GMP managed Prometheus, Grafana dashboards, 4 alerting policies |
| Reliability Engineering | Probe design, PDB configuration, rollback procedures, incident postmortems |
| Multi-service Architecture | 3-tier API (gateway + backend services), Cloud SQL Auth Proxy sidecar |

---

## Architecture Overview

```
Internet
   │
   ▼
GCP Cloud Armor (WAF + Rate Limiting)
   │
   ▼
GCE Load Balancer (Managed TLS)
   │
   ▼
GKE Autopilot Cluster (namespace: platform-app)
   ├── api-gateway          (Spring Cloud Gateway)
   ├── admin-service        (Business logic — admin/ops)
   └── consumer-service     (Business logic — end users)
          │
          ▼ (sidecar)
      Cloud SQL Auth Proxy ──► Cloud SQL MySQL (private IP)

Secrets:  GCP Secret Manager ◄── External Secrets Operator (Workload Identity)
Images:   Artifact Registry
Metrics:  Google Managed Prometheus ──► Grafana Cloud
GitOps:   ArgoCD (App-of-Apps) ◄── GitLab K8s repo
```

See [architecture/overview.md](architecture/overview.md) for the full narrative and design decisions.

---

## Repository Structure

```
├── terraform/              # IaC — reusable modules + dev/prod environments
├── kubernetes/             # Kustomize base manifests + overlays
├── argocd/                 # ArgoCD App-of-Apps definitions
├── ci-cd/                  # GitLab CI pipeline
├── monitoring/             # GMP PodMonitoring, alert policies, Grafana dashboard
├── security/               # Secrets management pattern, NetworkPolicy
└── docs/                   # Deployment guide, incident runbook, DR, Terraform workflow
```

---

## Key Engineering Decisions

### Why GKE Autopilot over Standard?
Autopilot manages node pools, OS patching, and bin-packing automatically. For a small platform team, this eliminates a class of operational toil (node sizing, spot instance tuning, node auto-provisioner configuration) and enforces security best practices (Workload Identity only, no SSH to nodes) at the cluster level.

### Why Kustomize over Helm?
The application configuration differences between dev and prod are surgical: image tags, Spring profile, management port, probe ports, and Cloud SQL instance name. Kustomize JSON patches express these changes precisely without a full templating layer. The base manifests are readable YAML; the overlays are diffs, not templates.

### Why ArgoCD App-of-Apps?
A single root Application in ArgoCD owns all service Applications. This means: one sync to bring up the full platform, one place to see drift across all services, and environment promotion happens by updating the K8s Git repo, not by running `kubectl apply` manually.

### Why Cloud Armor over application-layer rate limiting?
WAF and rate limiting at the load balancer layer means these controls apply before a single byte reaches the application pods. OWASP SQLi/XSS/RCE rules block malformed requests at the infrastructure boundary. Application-level rate limiting (Redis-based) handles per-user quotas; Cloud Armor handles volumetric attacks and injection attempts.

### Why External Secrets Operator over mounted secrets?
ESO with Workload Identity means: no service account key files in the cluster, secrets synced from GCP Secret Manager on a TTL, and secret rotation without pod restarts. The GCP SA → K8s SA binding is Terraform-managed and auditable.

### Management Port Separation
In production, the Spring Boot actuator (`/actuator/health`, `/actuator/prometheus`) runs on a separate port from the application server. This means: Prometheus scraping does not consume application thread pool capacity, and health probe failures do not conflict with traffic serving. See [docs/deployment-guide.md](docs/deployment-guide.md) for probe configuration details.

---

## Running Locally (Validation Only)

No GCP resources are provisioned by this repository without explicit `terraform apply`. To validate the Terraform and Kubernetes locally:

```bash
# Terraform format check
cd terraform/modules/gke-autopilot
terraform fmt -check

# Terraform validation (requires provider init)
terraform init -backend=false
terraform validate

# Kubernetes manifest rendering
kubectl kustomize kubernetes/overlays/prod
```

---

## Estimated Production Cost

If deployed as configured:

| Resource | Estimated monthly cost |
|---|---|
| GKE Autopilot (3 services × 1 replica) | ~$70–90 |
| Cloud SQL MySQL (db-custom-1-3840) | ~$40–50 |
| Memorystore Redis (1GB BASIC) | ~$25–30 |
| Artifact Registry + Cloud Storage | ~$5–10 |
| Cloud Armor (WAF policy + requests) | ~$5–15 |
| **Total** | **~$145–195/month** |

Costs scale with traffic and replicas. The dev environment uses smaller tiers and can be shut down between sessions.

---

## About

Built from hands-on experience designing and operating production multi-tenant infrastructure on GCP. All examples use generic placeholder values. No client data, credentials, or proprietary configurations are included.

Author: Chisom Ejiba — [github.com/chisomejiba](https://github.com/chisomejiba)
