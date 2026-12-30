#!/usr/bin/env bash
cd "$(dirname "$0")"
source ../lib.sh
echo "Day 19 – requests, limits & LimitRange"

res() { jp pod "$1" "{.spec.containers[0].resources.$2}"; }
waiting_or_last() { jp pod "$1" '{.status.containerStatuses[0].state.terminated.reason}{"\n"}{.status.containerStatuses[0].lastState.terminated.reason}' | grep -m1 .; }

for f in memory-demo memory-hog cpu-demo too-big limitrange defaulted too-small stress-api; do
  [[ -f $f.yaml ]] || eq "$f.yaml exists" missing present
done

eq "metrics API answers (kubectl top nodes)" "$(kubectl top nodes >/dev/null 2>&1 && echo yes || echo no)" yes

eq "memory-demo request/limit"     "$(res memory-demo requests.memory)/$(res memory-demo limits.memory)" 100Mi/200Mi
eq "memory-demo is Running"        "$(jp pod memory-demo '{.status.phase}')" Running
eq "memory-demo never restarted"   "$(jp pod memory-demo '{.status.containerStatuses[0].restartCount}')" 0
eq "memory-hog limit"              "$(res memory-hog limits.memory)" 200Mi
eq "memory-hog was OOMKilled"      "$(waiting_or_last memory-hog)" OOMKilled

eq "cpu-demo request/limit"        "$(res cpu-demo requests.cpu)/$(res cpu-demo limits.cpu)" 400m/900m
CPU="$(kubectl top pod cpu-demo --no-headers 2>/dev/null | awk '{print $2}' | tr -d m)"
eq "cpu-demo throttled near 900m (top says ${CPU:-nothing}m)" "$([[ -n $CPU && $CPU -ge 700 && $CPU -le 1000 ]] && echo yes || echo no)" yes

eq "too-big is Pending"            "$(jp pod too-big '{.status.phase}')" Pending
contains "too-big blocked on CPU"  "$(jp pod too-big '{.status.conditions[?(@.type=="PodScheduled")].message}')" "Insufficient cpu"

L='{.spec.limits[0]'
eq "LimitRange defaultRequest"     "$(jpn limits-lab limitrange resource-limits "$L.defaultRequest.cpu}/$L.defaultRequest.memory}")" 1/2Gi
eq "LimitRange default limit"      "$(jpn limits-lab limitrange resource-limits "$L.default.cpu}/$L.default.memory}")" 2/4Gi
eq "LimitRange min"                "$(jpn limits-lab limitrange resource-limits "$L.min.cpu}/$L.min.memory}")" 500m/512Mi
eq "LimitRange max"                "$(jpn limits-lab limitrange resource-limits "$L.max.cpu}/$L.max.memory}")" 4/8Gi
R='{.spec.containers[0].resources'
eq "defaulted got injected requests" "$(jpn limits-lab pod defaulted "$R.requests.cpu}/$R.requests.memory}")" 1/2Gi
eq "defaulted got injected limits"   "$(jpn limits-lab pod defaulted "$R.limits.cpu}/$R.limits.memory}")" 2/4Gi
eq "too-small was rejected (does not exist)" "$(jpn limits-lab pod too-small '{.metadata.name}')" ""
contains "too-small.yaml is refused by the LimitRange" "$(kubectl apply -f too-small.yaml --dry-run=server 2>&1)" "minimum cpu usage"

# Live test of the Python app, through the API server proxy (no port-forward needed)
eq "stress-api requests"           "$(res stress-api requests.cpu)/$(res stress-api requests.memory)" 100m/64Mi
eq "stress-api limits"             "$(res stress-api limits.cpu)/$(res stress-api limits.memory)" 500m/128Mi
eq "stress-api was OOMKilled"      "$(waiting_or_last stress-api)" OOMKilled
STATS="$(kubectl get --raw /api/v1/namespaces/default/pods/stress-api:8000/proxy/stats 2>/dev/null)"
contains "stress-api /stats sees the 128Mi cgroup limit" "$STATS" '"memory_limit":"134217728"'
contains "stress-api /stats sees the 500m CPU quota"     "$STATS" '"cpu_quota":"50000 100000"'

summary
