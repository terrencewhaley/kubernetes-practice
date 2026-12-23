#!/usr/bin/env bash
cd "$(dirname "$0")"
export ALLOW_NODE_STATE=1   # this day creates node taints/labels on purpose
source ../lib.sh
echo "Day 16 – taints and tolerations"

W1=cka-worker; W2=cka-worker2
# taint <node> <key> -> "value:effect"
taint() { jp node "$1" "{.spec.taints[?(@.key==\"$2\")].value}:{.spec.taints[?(@.key==\"$2\")].effect}"; }
# nodes_of <label> -> sorted unique node names of pods with that label
nodes_of() { kubectl get pods -l "$1" -o jsonpath='{.items[*].spec.nodeName}' 2>/dev/null | tr ' ' '\n' | sort -u | tr '\n' ' ' | sed 's/ $//'; }

eq "$W1 storage=ssd:NoSchedule" "$(taint $W1 storage)" ssd:NoSchedule
eq "$W2 storage=hdd:NoSchedule" "$(taint $W2 storage)" hdd:NoSchedule
eq "$W1 env=prod:NoSchedule"    "$(taint $W1 env)" prod:NoSchedule
eq "$W2 env=dev:NoSchedule"     "$(taint $W2 env)" dev:NoSchedule
eq "$W2 maint=true:NoExecute"   "$(taint $W2 maint)" true:NoExecute

eq "plain is Pending"           "$(jp pod plain '{.status.phase}')" Pending
eq "plain has no tolerations for storage" "$(jp pod plain '{.spec.tolerations[?(@.key=="storage")].key}')" ""

for f in ssd-app.yaml any-storage.yaml multi.yaml noexecute.yaml; do
  [[ -f $f ]] || eq "$f exists" missing present
done

eq "ssd-app replicas"           "$(jp deploy ssd-app '{.spec.replicas}')" 3
eq "ssd-app ready"              "$(jp deploy ssd-app '{.status.readyReplicas}')" 3
eq "ssd-app toleration Equal"   "$(jp deploy ssd-app '{.spec.template.spec.tolerations[?(@.key=="storage")].operator}')" Equal
eq "ssd-app toleration value"   "$(jp deploy ssd-app '{.spec.template.spec.tolerations[?(@.key=="storage")].value}')" ssd
eq "ssd-app pods only on $W1"   "$(nodes_of app=ssd-app)" $W1

eq "any-storage operator Exists" "$(jp pod any-storage '{.spec.tolerations[?(@.key=="storage")].operator}')" Exists
eq "any-storage running"         "$(jp pod any-storage '{.status.phase}')" Running
N=$(jp pod any-storage '{.spec.nodeName}')
eq "any-storage on a worker"     "$([[ $N == $W1 || $N == $W2 ]] && echo yes || echo "no ($N)")" yes

eq "multi replicas"             "$(jp deploy multi '{.spec.replicas}')" 2
eq "multi ready"                "$(jp deploy multi '{.status.readyReplicas}')" 2
eq "multi tolerates env=prod"   "$(jp deploy multi '{.spec.template.spec.tolerations[?(@.key=="env")].value}')" prod
eq "multi storage Exists"       "$(jp deploy multi '{.spec.template.spec.tolerations[?(@.key=="storage")].operator}')" Exists
eq "multi pods only on $W1"     "$(nodes_of app=multi)" $W1

eq "evictee was evicted"        "$(kubectl get pod evictee -o name 2>/dev/null)" ""
eq "survivor on $W2 via nodeName" "$(jp pod survivor '{.spec.nodeName}')" $W2
eq "survivor running"           "$(jp pod survivor '{.status.phase}')" Running
eq "survivor tolerationSeconds" "$(jp pod survivor '{.spec.tolerations[?(@.key=="maint")].tolerationSeconds}')" 3600

echo
echo "Reminder: remove all taints when done (see exercise.md)."
summary
