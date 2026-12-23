# Day 17 – Node Selector and Node Affinity

Course: Day 17 (`nodeSelector`, node labels, `nodeAffinity` required vs preferred, `In`/`NotIn`, AND vs OR, weights, labels not retroactive).
Nodes: `cka-control-plane`, `cka-worker`, `cka-worker2`. Default namespace. Put files in `day17-nodeselector-affinity/`.
Use `kubectl get pods -o wide` to see where pods land. **Do the tasks in order.** The checker depends on it.
Every Deployment uses `nginx:1.25`. The checker looks for the exact names given in bold.

## Tasks
1. Label `cka-worker` with `storage=ssd` and `cka-worker2` with `storage=hdd`.
2. **nodeSelector.** Deployment named **`ns-deploy`** (3 replicas, in `ns-deploy.yaml`) with `nodeSelector: storage=ssd`.
   All 3 pods must land on `cka-worker`.
3. Label `cka-worker` with `env=prod` as well. Then create Pod named **`ns-both`** (in `ns-both.yaml`) with a
   `nodeSelector` requiring **both** `storage=hdd` and `env=prod`. It must stay **Pending**. Read why with
   `kubectl describe pod ns-both`. Why can't `nodeSelector` express "hdd **or** ssd"?
4. **Required affinity, OR.** Deployment named **`na-or`** (3 replicas, in `na-or.yaml`) using
   `requiredDuringSchedulingIgnoredDuringExecution` with a single `matchExpressions` entry: key `storage`,
   operator `In`, values `ssd` and `hdd`. All 3 must be Running, and none on `cka-control-plane`.
5. **Required affinity, AND.** Deployment named **`na-and`** (2 replicas, in `na-and.yaml`) that requires
   `storage In [ssd]` **and** `env In [prod]` (two entries in the same `matchExpressions` list).
   Both pods must land on `cka-worker`.
6. **Anti-affinity.** Deployment named **`na-anti`** (2 replicas, in `na-anti.yaml`) that requires key `env`
   with operator **`NotIn`** and value `prod`. Both pods must land on `cka-worker2`.
   Why doesn't it land on `cka-control-plane`, which has no `env` label either?
7. **Preferred affinity.** Deployment named **`na-pref`** (6 replicas, in `na-pref.yaml`):
   - required: `storage In [ssd, hdd]`
   - preferred, `weight: 10`: `storage In [ssd]`
   - preferred, `weight: 5`: `storage In [hdd]`

   More of the 6 pods must land on `cka-worker` than on `cka-worker2`, and both nodes are allowed.
8. **Labels are not retroactive.** Label `cka-worker` with `tier=web`. Create Deployment named **`retro`**
   (2 replicas, in `retro.yaml`) with `nodeSelector: tier=web`. Both pods run on `cka-worker`.
   Now remove the `tier` label from `cka-worker`. The pods keep running. Delete **one** `retro` pod:
   its replacement must be **Pending**, leaving 1 Running and 1 Pending.

## When you're done
`./check.sh`, then remove the labels and workloads so the other checkers keep working:
```
kubectl delete deploy ns-deploy na-or na-and na-anti na-pref retro
kubectl delete pod ns-both --ignore-not-found
kubectl label node cka-worker  storage- env- tier-
kubectl label node cka-worker2 storage-
kubectl get nodes --show-labels
```

## Stretch
- Add an `Exists` rule (key `storage`, no values), then a `DoesNotExist` rule. What does each match?
- Label a node `cpu=8` and use `Gt`/`Lt` with a quoted string value. Why must the value be a string?
- Put two entries under `nodeSelectorTerms` (two `- matchExpressions` items) instead of two expressions in one. Is that AND or OR?
- Combine `nodeAffinity` with a taint on `cka-worker`. Which one decides whether the pod can land, and which decides where it wants to?
