# Day 18 – Taints & Tolerations vs. Node Affinity

Course: Day 18 (tolerations alone, affinity alone, neither, and both together).
Nodes: `cka-control-plane`, `cka-worker` ("Node1", the SSD node), `cka-worker2` ("Node2", the HDD node).
Default namespace. Put files in `day18-taints-vs-affinity/`.
Use `kubectl get pods -o wide` to see where pods land. **Do the tasks in order.** The checker depends on it.
Every workload uses `nginx:1.25`. The checker looks for the exact names given in bold.

Before you start, finish Day 17's cleanup (no leftover labels or taints on the workers).

## Tasks
1. Set up the nodes. `cka-worker`: label `storage=ssd` **and** taint `storage=ssd:NoSchedule`.
   `cka-worker2`: label `storage=hdd`, **no taint**.
2. **Tolerations only.** Deployment named **`tol-only`** (6 replicas, in `tol-only.yaml`) that tolerates
   `storage=ssd:NoSchedule` (operator `Equal`) and has **no** affinity. All 6 must be Running.
   Look at `-o wide`: at least one pod lands on `cka-worker2`. A toleration lets a pod onto the SSD node; it doesn't send it there.
3. **Affinity only.** Pod named **`aff-only`** (in `aff-only.yaml`) with required node affinity
   `storage In [ssd]` and **no** toleration. It must stay **Pending**. Read why with `kubectl describe pod aff-only`.
   Which node matched the label, and what stopped the pod there?
4. **Neither.** Pod named **`neither`** (in `neither.yaml`), no tolerations and no affinity. It must be Running
   on `cka-worker2`. Why can't it land on `cka-worker`? Now imagine this app really needs SSD storage
   but its spec doesn't say so. Would Kubernetes notice, or put it on the HDD node anyway?
5. **Both.** Deployment named **`both`** (3 replicas, in `both.yaml`) with the toleration from task 2 **and** required
   affinity `storage In [ssd]`. All 3 pods must land on `cka-worker` and nowhere else.
6. **The taint protects the node.** Deployment named **`intruder`** (4 replicas, in `intruder.yaml`) with no
   tolerations and no affinity. All 4 pods must land on `cka-worker2`. Why does the SSD node stay clear of them,
   even though it has free capacity?

## When you're done
`./check.sh`, then clean up so the other checkers keep working:
```
kubectl delete deploy tol-only both intruder
kubectl delete pod aff-only neither --ignore-not-found
kubectl taint nodes cka-worker storage=ssd:NoSchedule-
kubectl label node cka-worker  storage-
kubectl label node cka-worker2 storage-
kubectl get nodes -L storage
kubectl get nodes -o custom-columns=NAME:.metadata.name,TAINTS:.spec.taints   # only the control-plane taint should remain
```

## Stretch
- Remove the taint from `cka-worker` and recreate `intruder`. Do pods without affinity now land on the SSD node? What does that tell you about why you pair taints with affinity?
- Add a toleration to `aff-only` while it is Pending. Does it get scheduled without recreating it?
- Which one is the "keep others out" tool and which one is the "pull me in" tool?
- What happens to `both` if the label is removed from `cka-worker` but the taint stays?
