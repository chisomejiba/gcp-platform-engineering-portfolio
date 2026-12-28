# Disaster Recovery

Recovery procedures for the GKE Autopilot platform. Covers cluster loss, database recovery, and secrets restoration.

**RTO target:** 2 hours (full stack)  
**RPO target:** 24 hours (daily backup window; PITR available to 7 days)

---

## Scenario 1 — Full Cluster Loss

If the GKE cluster is deleted or irrecoverable:

### 1. Recreate the cluster via Terraform

```bash
cd terraform/environments/prod
terraform plan
terraform apply
```

GKE Autopilot is stateless (no manual node management). The cluster recreates in ~10 minutes.

### 2. Restore namespaces and core components

ArgoCD is installed on the cluster (not managed by ArgoCD itself to avoid bootstrapping paradox). Reinstall it:

```bash
kubectl create namespace argocd
kubectl apply -n argocd -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml
```

### 3. Apply the App-of-Apps root

```bash
kubectl apply -f argocd/root-prod.yaml
```

ArgoCD will sync all child Applications from the K8s config repo. Within ~5 minutes all Deployments will be running.

### 4. Verify ESO is syncing secrets

```bash
kubectl get externalsecret -n platform-app
# STATUS column should show "SecretSynced"
```

If ESO is not installed, deploy it via Helm before the App-of-Apps step:

```bash
helm repo add external-secrets https://charts.external-secrets.io
helm install external-secrets external-secrets/external-secrets -n external-secrets --create-namespace
```

---

## Scenario 2 — Database Recovery from Backup

Cloud SQL automated backups run daily. PITR (Point-In-Time Recovery) is available up to 7 days.

### Restore to a specific point in time

```bash
gcloud sql instances clone platform-mysql-prod platform-mysql-recovery \
  --point-in-time="2026-12-20T03:00:00Z"
```

After verifying data integrity on the clone:

```bash
# Update the Cloud SQL Auth Proxy instance connection name in the deployment
# to point to the recovery instance, then run a full migration test.
# When confirmed, rename or swap the instance.
```

> **Note:** Cloud SQL instance names cannot be reused immediately after deletion. Plan for a brief name transition window if replacing the primary instance.

### Restore a specific database from automated backup

In Cloud Console: SQL → platform-mysql-prod → Backups → Restore.

Or via gcloud:
```bash
gcloud sql backups restore BACKUP_ID \
  --restore-instance=platform-mysql-prod
```

---

## Scenario 3 — Secret Manager Secret Lost or Corrupted

All secrets are stored in GCP Secret Manager. The application never writes secrets back; Secret Manager is the source of truth.

If a secret is accidentally deleted:

1. Check if a previous version exists:
   ```bash
   gcloud secrets versions list SECRET_NAME
   ```

2. If a previous version exists, re-enable it:
   ```bash
   gcloud secrets versions enable VERSION_NUMBER --secret=SECRET_NAME
   ```

3. If no version exists, recreate from the canonical secret inventory in `security/secrets-management.md` and rotate all affected credentials.

4. Force ESO to resync:
   ```bash
   kubectl annotate externalsecret app-secret -n platform-app \
     force-sync=$(date +%s) --overwrite
   ```

---

## Runbook Contacts

| Component | Owner | Escalation |
|---|---|---|
| GKE / Terraform | Platform team | GCP Support |
| Cloud SQL | Platform team | GCP Support |
| Application secrets | App team | Secret rotation procedure |
| ArgoCD | Platform team | Manual `kubectl apply -k` as fallback |

---

## Validation Checklist After Recovery

- [ ] All pods in `platform-app` namespace are `Running` and `2/2`
- [ ] `kubectl get externalsecret -n platform-app` shows `SecretSynced`
- [ ] `GET https://api.example.com/actuator/health` returns `{"status":"UP"}`
- [ ] Cloud SQL connections visible in GCP console (active connections > 0)
- [ ] ArgoCD shows all Applications as `Synced` and `Healthy`
- [ ] Alert policies re-enabled in Cloud Monitoring
