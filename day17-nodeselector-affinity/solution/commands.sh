# 1
kubectl label node cka-worker storage=ssd
kubectl label node cka-worker2 storage=hdd

# 2
kubectl apply -f ns-deploy.yaml
kubectl get pods -o wide

# 3  no node has BOTH storage=hdd and env=prod; nodeSelector is AND-only, no OR
kubectl label node cka-worker env=prod
kubectl apply -f ns-both.yaml
kubectl describe pod ns-both | tail -5

# 4-7
kubectl apply -f na-or.yaml -f na-and.yaml -f na-anti.yaml -f na-pref.yaml
kubectl get pods -o wide
# na-anti: the control plane is excluded by its NoSchedule taint, not by affinity

# 8  labels are only read at scheduling time
kubectl label node cka-worker tier=web
kubectl apply -f retro.yaml
kubectl label node cka-worker tier-
kubectl get pods -l app=retro            # still Running
kubectl delete pod $(kubectl get pods -l app=retro -o name | head -1)
kubectl get pods -l app=retro            # replacement is Pending

# cleanup
kubectl delete deploy ns-deploy na-or na-and na-anti na-pref retro
kubectl delete pod ns-both --ignore-not-found
kubectl label node cka-worker storage- env- tier-
kubectl label node cka-worker2 storage-
