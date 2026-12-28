# Architecture Overview

## Platform Summary

A multi-service backend platform serving a mobile application with separate admin and consumer-facing APIs. The platform runs on GKE Autopilot in a single GCP region with a GitOps-driven deployment model.

---

## Component Diagram

```mermaid
graph TD
    Mobile[Mobile App] -->|HTTPS| CA[Cloud Armor WAF]
    CA -->|Pass| LB[GCP Load Balancer\nManaged TLS cert]
    LB --> GW[api-gateway\nSpring Cloud Gateway]

    GW --> AS[admin-service\nAdmin/Ops API]
    GW --> CS[consumer-service\nConsumer API]

    AS --> PROXY_A[Cloud SQL Auth Proxy\nsidecar container]
    CS --> PROXY_C[Cloud SQL Auth Proxy\nsidecar container]
    PROXY_A --> SQL[(Cloud SQL MySQL\nprivate IP)]
    PROXY_C --> SQL

    AS --> REDIS[(Memorystore Redis\nprivate IP)]
    CS --> REDIS
    GW --> REDIS

    ESO[External Secrets Operator] -->|Workload Identity| SM[GCP Secret Manager]
    ESO -->|sync| K8SSEC[Kubernetes Secrets]
    AS --> K8SSEC
    CS --> K8SSEC
    GW --> K8SSEC

    ARGOCD[ArgoCD\nApp-of-Apps] -->|GitOps sync| GW
    ARGOCD --> AS
    ARGOCD --> CS

    GMP[Google Managed Prometheus] -->|scrape :9101/actuator/prometheus| AS
    GMP -->|scrape :9201/actuator/prometheus| CS
    GMP --> GRAFANA[Grafana Cloud\ndashboard]

    CI[GitLab CI] -->|push image| AR[Artifact Registry]
    CI -->|update image tag in K8s repo| ARGOCD
```

---

## Network Topology

```
┌─────────────────────────────────────────────────────────┐
│  GCP Project                                             │
│                                                          │
│  ┌────────────────────────────────────────────────────┐  │
│  │  VPC: platform-vpc                                 │  │
│  │                                                    │  │
│  │  ┌──────────────────────────────────────────────┐  │  │
│  │  │  GKE Autopilot Cluster                       │  │  │
│  │  │  Namespace: platform-app                     │  │  │
│  │  │                                              │  │  │
│  │  │  api-gateway pod                             │  │  │
│  │  │  admin-service pod (+ sql-proxy sidecar)     │  │  │
│  │  │  consumer-service pod (+ sql-proxy sidecar)  │  │  │
│  │  └──────────────────────────────────────────────┘  │  │
│  │                                                    │  │
│  │  Cloud SQL MySQL (private IP, no public endpoint)  │  │
│  │  Memorystore Redis (private IP, VPC-native)        │  │
│  │                                                    │  │
│  └────────────────────────────────────────────────────┘  │
│                                                          │
│  Artifact Registry (us-central1)                         │
│  GCP Secret Manager (global)                             │
│  Cloud Armor (global, attached to LB backend)            │
└─────────────────────────────────────────────────────────┘
```

---

## Service Responsibilities

### api-gateway
- Receives all inbound HTTP traffic
- Routes requests to admin-service or consumer-service based on path prefix
- Applies Redis-backed rate limiting per route
- Does not hold business logic or database connections

### admin-service
- Platform operations API (user management, analytics, configuration)
- Connects to Cloud SQL via Cloud SQL Auth Proxy sidecar
- Sends transactional emails via external SMTP
- Publishes messages to Redis streams consumed by consumer-service

### consumer-service
- End-user API (mobile app backend)
- Connects to Cloud SQL via Cloud SQL Auth Proxy sidecar
- Consumes Redis stream messages (notifications, OTP delivery)
- Writes profile images to Cloud Storage

---

## Kubernetes Pod Architecture

Each service pod follows this pattern:

```
Pod
├── app container (port 9100 — application, port 9101 — actuator/management)
└── cloud-sql-proxy container (port 3306 — proxies to Cloud SQL private IP)
```

The management port separation is intentional — see [../docs/deployment-guide.md](../docs/deployment-guide.md#management-port-separation) for details.

---

## GitOps Flow

```
Developer pushes code
       │
       ▼
GitLab CI runs:
  1. lint + test
  2. docker build
  3. push image to Artifact Registry
  4. update image tag in K8s Git repo
       │
       ▼
ArgoCD detects Git repo change
       │
       ▼
ArgoCD syncs the affected Application
       │
       ▼
GKE Autopilot performs rolling update (maxUnavailable: 0)
```

---

## Environments

| Attribute | Dev | Prod |
|---|---|---|
| Cloud SQL tier | db-g1-small | db-custom-1-3840 |
| Cloud SQL backups | 7-day retention | 30-day retention + PITR |
| Redis tier | BASIC 1GB | BASIC 1GB |
| Replicas | 1 per service | 1 per service (scale to 2 when quota allows) |
| Spring profile | `docker-test` | `docker-prod` |
| Management port | 9100 (same as app) | 9101 / 9201 (separated) |
| Cloud Armor | Not attached | Attached to LB backend |
| ArgoCD | Shares prod cluster | Prod cluster |

---

## Security Design

### Principle of Least Privilege
Every pod has a dedicated GCP service account with only the permissions it needs:
- `api-gateway-sa` → Secret Manager read only
- `admin-sa` → Secret Manager read + Cloud SQL client
- `consumer-sa` → Secret Manager read + Cloud SQL client + Storage objectAdmin (profile images bucket only)

No service account has Editor or Owner on the project.

### Workload Identity
Pods authenticate to GCP APIs using Kubernetes service account tokens exchanged for GCP access tokens — no service account key files in the cluster.

### Secret Management
Secrets live in GCP Secret Manager. External Secrets Operator syncs them into Kubernetes Secrets on a TTL. No secrets are stored in Git.

### Container Hardening
All containers run with:
```yaml
securityContext:
  runAsNonRoot: true
  runAsUser: 1000
  allowPrivilegeEscalation: false
  capabilities:
    drop: ["ALL"]
```
