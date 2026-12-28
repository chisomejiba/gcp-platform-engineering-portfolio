# Incident Runbook — Platform Engineering

This runbook documents real incidents encountered operating a GKE Autopilot platform running Spring Boot microservices. Each entry includes the root cause, the misleading surface symptom, and the fix.

---

## Incident 001 — CreateContainerConfigError: runAsNonRoot without runAsUser

**Severity:** High (service not starting)  
**Time to resolve:** ~45 minutes  

### Symptom

Pod stuck in `CreateContainerConfigError`. `kubectl describe pod` shows:

```
Error: container has runAsNonRoot and image has non-numeric user (spring), cannot verify user is non-root
```

### Root Cause

The Dockerfile set `USER spring` (a named string). The Kubernetes `securityContext` had `runAsNonRoot: true` but no `runAsUser` field.

Kubernetes cannot resolve a named user to a UID at admission time — it only receives the image manifest, which does not include `/etc/passwd`. Without a numeric UID, the kubelet cannot verify the `runAsNonRoot` constraint and refuses to start the container.

### Fix

Add `runAsUser: 1000` to the container's `securityContext` alongside `runAsNonRoot: true`. The numeric UID must match what the Dockerfile `USER` resolves to.

```yaml
securityContext:
  runAsNonRoot: true
  runAsUser: 1000          # numeric UID of the "spring" user in the image
  allowPrivilegeEscalation: false
  capabilities:
    drop: ["ALL"]
```

### Lesson

Always pair `runAsNonRoot: true` with an explicit `runAsUser: <numeric-uid>` when the Docker image uses a named user. The two fields address different enforcement points: `runAsNonRoot` is a cluster admission check, `runAsUser` is what the container process actually runs as.

---

## Incident 002 — CrashLoopBackOff after adding MANAGEMENT_SERVER_PORT

**Severity:** High (service restarting continuously)  
**Time to resolve:** ~2 hours  

### Symptom

Deployment applied successfully. Pod starts, then cycles between `Running` and `CrashLoopBackOff` with no application-level error in logs. The app itself appears healthy — it logs "Started Application in X seconds".

### Root Cause

The prod Kustomize overlay added `MANAGEMENT_SERVER_PORT=9101` to move Spring Boot's management endpoints (including `/actuator/health`) from port 9100 to port 9101.

The overlay added the env var but did not patch the probe definitions. All three probes (startup, liveness, readiness) still pointed to port 9100.

After the management port moved:
- Port 9100 serves application traffic (no `/actuator/*` paths)
- Probes hit port 9100 → receive 404 → probe fails
- After 3 failures, kubelet kills the pod as unhealthy
- Pod restarts, same cycle

The misleading part: the app printed a healthy startup log before the probe failure, so the app itself was fine.

### Fix

The env var and all three probe port values must be patched atomically in the same overlay:

```yaml
# In overlays/prod/kustomization.yaml
patches:
  - patch: |-
      - op: add
        path: /spec/template/spec/containers/0/env/-
        value:
          name: MANAGEMENT_SERVER_PORT
          value: "9101"
      - op: replace
        path: /spec/template/spec/containers/0/startupProbe/httpGet/port
        value: 9101
      - op: replace
        path: /spec/template/spec/containers/0/livenessProbe/httpGet/port
        value: 9101
      - op: replace
        path: /spec/template/spec/containers/0/readinessProbe/httpGet/port
        value: 9101
    target:
      kind: Deployment
      name: api-service
```

### Lesson

Any environment variable that changes the port a probe depends on must be introduced in the same commit as the probe patch. Treat them as a single atomic unit — if the env var ships without the probe patch, the deployment will appear to roll out successfully then start crashlooping.

---

## Incident 003 — PodDisruptionBudget deadlock during node eviction

**Severity:** Medium (cluster upgrade blocked)  
**Trigger:** GKE Autopilot automatic node pool upgrade  

### Symptom

GKE Autopilot node upgrade stalls. One node remains in `Cordoning` state for >30 minutes. `kubectl get events` shows:

```
Warning  FailedEviction  pod/api-service-xxx  Cannot evict pod as it would violate the pod's disruption budget.
```

### Root Cause

The PodDisruptionBudget was set to `minAvailable: 1`. The deployment was running exactly 1 replica (the minimum). The upgrade needed to evict the pod to drain the node, but doing so would bring the running count below `minAvailable: 1`. GKE respects the PDB and waits indefinitely.

This is not a GKE bug — it is working as designed. The PDB correctly blocked the eviction. The gap was: the PDB was written for 2-replica steady state, but scaled down to 1 for cost reasons and the PDB was not updated.

### Fix

Three options (in order of preference):

1. **Scale to 2 replicas before cluster maintenance.** The upgrade can evict one pod, the other stays running, `minAvailable: 1` is satisfied. Scale back down after.

2. **Change to `maxUnavailable: 1` when running 1 replica.** This always permits the eviction. Accepts 100% downtime during the eviction window (a few seconds for a healthy pod to restart elsewhere).

3. **Temporarily patch the PDB** before a planned upgrade:
   ```bash
   kubectl patch pdb api-service -n platform-app \
     --type=merge -p '{"spec":{"minAvailable":0}}'
   # After upgrade completes:
   kubectl patch pdb api-service -n platform-app \
     --type=merge -p '{"spec":{"minAvailable":1}}'
   ```

### Lesson

A PDB with `minAvailable: N` and `minReplicas: N` in the HPA creates a mathematically impossible eviction constraint. Either the PDB value must be strictly less than the minimum replica count, or the minimum replica count must be strictly greater than the PDB value. These two settings need to be reviewed together.

---

## Diagnostic Quick Reference

| Symptom | First command | Likely cause |
|---|---|---|
| `CreateContainerConfigError` | `kubectl describe pod <name>` | Named user in Dockerfile without numeric `runAsUser` |
| `CrashLoopBackOff` with healthy app logs | `kubectl logs <name> --previous` then check probe config | Probe port mismatch after `MANAGEMENT_SERVER_PORT` |
| Node drain stalled >15 min | `kubectl get events -n <ns>` | PDB blocking eviction |
| Pod pending on Autopilot | `kubectl describe pod` → look for `Insufficient` | Resource request exceeds Autopilot node profile |
| `ImagePullBackOff` | `kubectl describe pod` → Events section | SA lacks `artifactregistry.reader` or image tag does not exist |
