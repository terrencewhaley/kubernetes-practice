#!/usr/bin/env bash
cd "$(dirname "$0")"
export ALLOW_NODE_STATE=1   # this day creates node taints/labels on purpose
source ../lib.sh
echo "Day 18 – taints & tolerations vs node affinity"

W1=cka-worker; W2=cka-worker2
R=requiredDuringSchedulingIgnoredDuringExecution
label() { jp node "$1" "{.metadata.labels.$2}"; }
nodes_of() { kubectl get pods -l "$1" -o jsonpath='{.items[*].spec.nodeName}' 2>/dev/null | tr ' ' '\n' | sort -u | tr '\n' ' ' | sed 's/ $//'; }
count_on() { kubectl get pods -l "$1" -o jsonpath='{.items[*].spec.nodeName}' 2>/dev/null | tr ' ' '\n' | grep -cx "$2"; }

for f in tol-only.yaml aff-only.yaml neither.yaml both.yaml intruder.yaml; do
  [[ -f $f ]] || eq "$f exists" missing present
done

eq "$W1 label storage=ssd"        "$(label $W1 storage)" ssd
eq "$W2 label storage=hdd"        "$(label $W2 storage)" hdd
eq "$W1 taint storage=ssd:NoSchedule" "$(jp node $W1 '{.spec.taints[?(@.key=="storage")].value}:{.spec.taints[?(@.key=="storage")].effect}')" ssd:NoSchedule
eq "$W2 has no storage taint"     "$(jp node $W2 '{.spec.taints[?(@.key=="storage")].key}')" ""

TOL='.spec.template.spec.tolerations[?(@.key=="storage")]'
NA='.spec.template.spec.affinity.nodeAffinity'

eq "tol-only replicas"            "$(jp deploy tol-only '{.spec.replicas}')" 6
eq "tol-only ready"               "$(jp deploy tol-only '{.status.readyReplicas}')" 6
eq "tol-only toleration Equal ssd" "$(jp deploy tol-only "{$TOL.operator}:{$TOL.value}:{$TOL.effect}")" Equal:ssd:NoSchedule
eq "tol-only has no affinity"     "$(jp deploy tol-only '{.spec.template.spec.affinity}')" ""
eq "tol-only: at least one pod on $W2" "$([[ $(count_on app=tol-only $W2) -ge 1 ]] && echo yes || echo no)" yes

eq "aff-only is Pending"          "$(jp pod aff-only '{.status.phase}')" Pending
eq "aff-only affinity storage In ssd" "$(jp pod aff-only "{.spec.affinity.nodeAffinity.$R.nodeSelectorTerms[0].matchExpressions[0].key}:{.spec.affinity.nodeAffinity.$R.nodeSelectorTerms[0].matchExpressions[0].operator}:{.spec.affinity.nodeAffinity.$R.nodeSelectorTerms[0].matchExpressions[0].values[0]}")" storage:In:ssd
eq "aff-only has no storage toleration" "$(jp pod aff-only '{.spec.tolerations[?(@.key=="storage")].key}')" ""

eq "neither is Running"           "$(jp pod neither '{.status.phase}')" Running
eq "neither on $W2"               "$(jp pod neither '{.spec.nodeName}')" $W2
eq "neither has no storage toleration" "$(jp pod neither '{.spec.tolerations[?(@.key=="storage")].key}')" ""
eq "neither has no affinity"      "$(jp pod neither '{.spec.affinity}')" ""

eq "both replicas"                "$(jp deploy both '{.spec.replicas}')" 3
eq "both ready"                   "$(jp deploy both '{.status.readyReplicas}')" 3
eq "both toleration Equal ssd"    "$(jp deploy both "{$TOL.operator}:{$TOL.value}:{$TOL.effect}")" Equal:ssd:NoSchedule
eq "both affinity storage In ssd" "$(jp deploy both "{$NA.$R.nodeSelectorTerms[0].matchExpressions[0].key}:{$NA.$R.nodeSelectorTerms[0].matchExpressions[0].operator}:{$NA.$R.nodeSelectorTerms[0].matchExpressions[0].values[0]}")" storage:In:ssd
eq "both pods only on $W1"        "$(nodes_of app=both)" $W1

eq "intruder replicas"            "$(jp deploy intruder '{.spec.replicas}')" 4
eq "intruder ready"               "$(jp deploy intruder '{.status.readyReplicas}')" 4
eq "intruder has no storage toleration" "$(jp deploy intruder "{$TOL.key}")" ""
eq "intruder pods only on $W2"    "$(nodes_of app=intruder)" $W2

echo
echo "Reminder: remove the taint and labels when done (see exercise.md)."
summary
