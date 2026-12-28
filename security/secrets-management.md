# Secrets Management

## Overview

Secrets are managed using **External Secrets Operator (ESO)** with **GCP Secret Manager** as the backend. No secrets are stored in Kubernetes manifests, Git, or environment variable files.

## Flow

```
GCP Secret Manager
        │
        │  ESO SecretStore (Workload Identity)
        ▼
 Kubernetes Secret
        │
        │  envFrom in Pod spec
        ▼
  Application container
```

The ESO controller runs in the cluster and uses **Workload Identity** to authenticate to Secret Manager — no service account key files are involved.

## ESO Resources

### ClusterSecretStore

Configured once per cluster. References the GCP SA that has `secretmanager.secretAccessor` on the relevant secrets:

```yaml
apiVersion: external-secrets.io/v1beta1
kind: ClusterSecretStore
metadata:
  name: gcp-secret-store
spec:
  provider:
    gcpsm:
      projectID: my-gcp-project-id
      auth:
        workloadIdentity:
          clusterLocation: us-central1
          clusterName: platform-cluster
          serviceAccountRef:
            name: eso-sa
            namespace: external-secrets
```

### ExternalSecret

One per application, declares which GCP secrets to sync into which K8s Secret keys:

```yaml
apiVersion: external-secrets.io/v1beta1
kind: ExternalSecret
metadata:
  name: app-secret
  namespace: platform-app
spec:
  refreshInterval: 1h
  secretStoreRef:
    name: gcp-secret-store
    kind: ClusterSecretStore
  target:
    name: app-secret
    creationPolicy: Owner
  data:
    - secretKey: DB_PASSWORD
      remoteRef:
        key: platform-db-password
    - secretKey: JWT_SECRET
      remoteRef:
        key: platform-jwt-secret
```

## Secret Naming Convention

| K8s key | GCP Secret Manager name |
|---|---|
| `DB_PASSWORD` | `platform-db-password` |
| `JWT_SECRET` | `platform-jwt-secret` |
| `REDIS_PASSWORD` | `platform-redis-password` |
| `MAIL_PASSWORD` | `platform-mail-password` |
| `PAYSTACK_SECRET_KEY` | `platform-paystack-secret` |

## Secret Rotation

1. Create a new version in GCP Secret Manager:
   ```bash
   echo -n "new-value" | gcloud secrets versions add SECRET_NAME --data-file=-
   ```

2. ESO will pick up the new version on the next sync cycle (default: 1 hour). Force immediate sync:
   ```bash
   kubectl annotate externalsecret app-secret -n platform-app \
     force-sync=$(date +%s) --overwrite
   ```

3. Verify the K8s Secret was updated:
   ```bash
   kubectl get secret app-secret -n platform-app -o jsonpath='{.data.DB_PASSWORD}' | base64 -d
   ```

4. If the application caches the secret value at startup, rolling restart the deployment to pick up the new value:
   ```bash
   kubectl rollout restart deployment/api-service -n platform-app
   ```

## Security Boundaries

- **GCP SA IAM bindings** grant `secretmanager.secretAccessor` on specific secrets — not `secretmanager.admin` on the whole project. See `terraform/modules/iam/main.tf` for the exact bindings.
- **Secret versions** are never disabled or deleted automatically — always verify a rotation worked before disabling the old version.
- **No secrets in Git**: `.gitignore` covers `*.env`, `*.tfvars`, `credentials.json`. CI/CD variables store temporary credentials in GitLab CI secrets, not in the repo.
