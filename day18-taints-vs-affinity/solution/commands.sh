# 1  label AND taint the SSD node; the HDD node gets a label only
kubectl label node cka-worker  storage=ssd --overwrite
kubectl label node cka-worker2 storage=hdd --overwrite
kubectl taint nodes cka-worker storage=ssd:NoSchedule

# 2  toleration only: allowed onto the SSD node, but not pulled there
kubectl apply -f tol-only.yaml
kubectl get pods -l app=tol-only -o wide

# 3  affinity only: the label matches cka-worker, but its taint is untolerated -> Pending
kubectl apply -f aff-only.yaml
kubectl describe pod aff-only | tail -5

# 4  neither: the taint keeps it off cka-worker, so it lands on cka-worker2
kubectl apply -f neither.yaml

# 5  both: toleration lets it in, affinity sends it there
kubectl apply -f both.yaml
kubectl get pods -l app=both -o wide

# 6  the taint is what keeps strangers off the SSD node
kubectl apply -f intruder.yaml
kubectl get pods -l app=intruder -o wide

# cleanup
kubectl delete deploy tol-only both intruder
kubectl delete pod aff-only neither --ignore-not-found
kubectl taint nodes cka-worker storage=ssd:NoSchedule-
kubectl label node cka-worker  storage-
kubectl label node cka-worker2 storage-
