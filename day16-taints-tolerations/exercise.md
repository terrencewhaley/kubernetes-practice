# Day 16 – Taints and Tolerations

Course: Day 16 (taints, tolerations, effects, `Equal` vs `Exists`, multiple taints, `nodeName` bypass).
Nodes: `cka-control-plane`, `cka-worker`, `cka-worker2`. Default namespace. Put files in `day16-taints-tolerations/`.
Use `kubectl get pods -o wide` to see where pods land. **Do the tasks in order.** The checker depends on it.

## Tasks
1. Taint `cka-worker` with `storage=ssd:NoSchedule` and `cka-worker2` with `storage=hdd:NoSchedule`.
2. Pod `plain` (`nginx:1.25`, no tolerations). It must stay **Pending**. Use `kubectl describe pod plain` to read why,
   and explain why it doesn't go to `cka-control-plane` either.
3. Deployment `ssd-app` (`nginx:1.25`, 3 replicas, in `ssd-app.yaml`) that tolerates `storage=ssd:NoSchedule`
   with operator **`Equal`**. All 3 pods must land on `cka-worker`.
4. Pod `any-storage` (`nginx:1.25`, in `any-storage.yaml`) that tolerates **any** `storage` taint (operator **`Exists`**,
   no value). It must be Running on one of the two workers.
5. Add a second taint to each worker: `env=prod:NoSchedule` on `cka-worker`, `env=dev:NoSchedule` on `cka-worker2`.
   Then create Deployment `multi` (`nginx:1.25`, 2 replicas, in `multi.yaml`) that tolerates any `storage` taint **and**
   only `env=prod`. Both pods must land on `cka-worker`. Did the `ssd-app` pods get kicked off by the new taint?
6. **NoExecute.** In `noexecute.yaml`, create two Pods. Both use `nginx:1.25` and are pinned to `cka-worker2`
   with `spec.nodeName`. The checker looks for these exact Pod names:
   - Pod named **`evictee`**: no tolerations.
   - Pod named **`survivor`**: one toleration for key `maint`, value `"true"`, effect `NoExecute`,
     with `tolerationSeconds: 3600`.

   Confirm both are Running (why can they run on a node tainted `NoSchedule`?). Then taint `cka-worker2` with
   `maint=true:NoExecute` and watch `evictee` disappear while `survivor` stays.

## When you're done
`./check.sh`, then **remove every taint** so the other checkers keep working:
```
kubectl taint nodes cka-worker  storage=ssd:NoSchedule- env=prod:NoSchedule-
kubectl taint nodes cka-worker2 storage=hdd:NoSchedule- env=dev:NoSchedule- maint=true:NoExecute-
kubectl delete pod plain any-storage survivor --ignore-not-found
kubectl delete deploy ssd-app multi
kubectl describe nodes | grep -i taints      # only the control-plane taint should remain
```

## Stretch
- Change `ssd-app` to 10 replicas. Do any land on an untainted node? (Remove the `cka-worker2` taints first to have one.) A toleration lets a pod *onto* a node; it doesn't pull it *to* one. What would? (Next lecture: node affinity.)
- Taint a node `PreferNoSchedule`. When does the scheduler still use it?
- What does a toleration with only `operator: Exists` (no key, no effect) tolerate?
- What happens when `tolerationSeconds` runs out on `survivor`?
