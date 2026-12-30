# Run from day19-requests-limits/solution

# 1  kind's kubelets use self-signed certs, hence --kubelet-insecure-tls
kubectl top nodes
kubectl get deploy metrics-server -n kube-system -o jsonpath='{.spec.template.spec.containers[0].args}'

# 2-3  under the limit runs; over it is OOMKilled (exit 137) by the cgroup, even with free node memory
kubectl apply -f memory-demo.yaml -f memory-hog.yaml
kubectl get pod memory-hog -o jsonpath='{.status.containerStatuses[0].lastState.terminated}'

# 4  CPU is compressible: the container is throttled, not killed
kubectl apply -f cpu-demo.yaml
kubectl top pod cpu-demo

# 5  the scheduler counts requests, not usage
kubectl apply -f too-big.yaml
kubectl describe pod too-big | tail -5
kubectl describe node cka-worker

# 6-7
kubectl create ns limits-lab
kubectl apply -f limitrange.yaml -f defaulted.yaml
kubectl get pod defaulted -n limits-lab -o jsonpath='{.spec.containers[0].resources}'
kubectl apply -f too-small.yaml   # Forbidden: minimum cpu usage per Container is 500m

# 8-9
docker build -t stress-api:1.0 ..
kind load docker-image stress-api:1.0 --name cka
kubectl apply -f stress-api.yaml
kubectl wait --for=condition=Ready pod/stress-api --timeout=60s
IP=$(kubectl get pod stress-api -o jsonpath='{.status.podIP}')
kubectl run probe --image=stress-api:1.0 --image-pull-policy=Never --restart=Never --rm -i -- python probe_test.py "http://$IP:8000"

# cleanup
kubectl delete pod memory-demo memory-hog cpu-demo too-big stress-api
kubectl delete ns limits-lab
