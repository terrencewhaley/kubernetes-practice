# 1
kubectl taint nodes cka-worker  storage=ssd:NoSchedule
kubectl taint nodes cka-worker2 storage=hdd:NoSchedule
kubectl describe nodes | grep -i taints

# 2  Pending: both workers tainted, and the control plane has node-role.kubernetes.io/control-plane:NoSchedule
kubectl run plain --image=nginx:1.25
kubectl describe pod plain | tail -5

# 3 & 4
kubectl apply -f ssd-app.yaml -f any-storage.yaml
kubectl get pods -o wide

# 5  NoSchedule only affects NEW scheduling, so ssd-app pods stay put
kubectl taint nodes cka-worker  env=prod:NoSchedule
kubectl taint nodes cka-worker2 env=dev:NoSchedule
kubectl apply -f multi.yaml

# 6  nodeName skips the scheduler, so NoSchedule taints don't apply; NoExecute is enforced on the node and evicts
kubectl apply -f noexecute.yaml
kubectl get pods -o wide
kubectl taint nodes cka-worker2 maint=true:NoExecute
kubectl get pods -o wide -w     # evictee terminates, survivor stays (for 3600s)

# cleanup: trailing '-' removes a taint
kubectl taint nodes cka-worker  storage=ssd:NoSchedule- env=prod:NoSchedule-
kubectl taint nodes cka-worker2 storage=hdd:NoSchedule- env=dev:NoSchedule- maint=true:NoExecute-
kubectl delete pod plain any-storage survivor --ignore-not-found
kubectl delete deploy ssd-app multi
