#!/usr/bin/env bash
cd "$(dirname "$0")"
export ALLOW_NODE_STATE=1   # this day creates node taints/labels on purpose
source ../lib.sh
echo "Day 17 – nodeSelector and node affinity"

W1=cka-worker; W2=cka-worker2; CP=cka-control-plane
label() { jp node "$1" "{.metadata.labels.$2}"; }
nodes_of() { kubectl get pods -l "$1" -o jsonpath='{.items[*].spec.nodeName}' 2>/dev/null | tr ' ' '\n' | sort -u | tr '\n' ' ' | sed 's/ $//'; }
count_on() { kubectl get pods -l "$1" -o jsonpath='{.items[*].spec.nodeName}' 2>/dev/null | tr ' ' '\n' | grep -cx "$2"; }

for f in ns-deploy.yaml ns-both.yaml na-or.yaml na-and.yaml na-anti.yaml na-pref.yaml retro.yaml; do
  [[ -f $f ]] || eq "$f exists" missing present
done

eq "$W1 storage=ssd" "$(label $W1 storage)" ssd
eq "$W2 storage=hdd" "$(label $W2 storage)" hdd
eq "$W1 env=prod"    "$(label $W1 env)" prod
eq "$W1 tier label removed" "$(label $W1 tier)" ""

eq "ns-deploy replicas"        "$(jp deploy ns-deploy '{.spec.replicas}')" 3
eq "ns-deploy nodeSelector"    "$(jp deploy ns-deploy '{.spec.template.spec.nodeSelector.storage}')" ssd
eq "ns-deploy ready"           "$(jp deploy ns-deploy '{.status.readyReplicas}')" 3
eq "ns-deploy pods only on $W1" "$(nodes_of app=ns-deploy)" $W1

eq "ns-both is Pending"        "$(jp pod ns-both '{.status.phase}')" Pending
eq "ns-both selects storage=hdd" "$(jp pod ns-both '{.spec.nodeSelector.storage}')" hdd
eq "ns-both selects env=prod"  "$(jp pod ns-both '{.spec.nodeSelector.env}')" prod

R=requiredDuringSchedulingIgnoredDuringExecution
P=preferredDuringSchedulingIgnoredDuringExecution
NA='.spec.template.spec.affinity.nodeAffinity'

eq "na-or ready"               "$(jp deploy na-or '{.status.readyReplicas}')" 3
eq "na-or operator In"         "$(jp deploy na-or "{$NA.$R.nodeSelectorTerms[0].matchExpressions[0].operator}")" In
eq "na-or values"              "$(jp deploy na-or "{$NA.$R.nodeSelectorTerms[0].matchExpressions[0].values}" | tr -d '[]"' | tr ',' '\n' | sort | tr '\n' ' ')" "hdd ssd "
eq "na-or not on control plane" "$(count_on app=na-or $CP)" 0

eq "na-and ready"              "$(jp deploy na-and '{.status.readyReplicas}')" 2
eq "na-and has 2 expressions in one term" "$(jp deploy na-and "{$NA.$R.nodeSelectorTerms[0].matchExpressions[*].key}" | tr ' ' '\n' | sort | tr '\n' ' ')" "env storage "
eq "na-and has a single term"  "$(jp deploy na-and "{$NA.$R.nodeSelectorTerms[*].matchExpressions[0].key}" | wc -w | tr -d ' ')" 1
eq "na-and pods only on $W1"   "$(nodes_of app=na-and)" $W1

eq "na-anti ready"             "$(jp deploy na-anti '{.status.readyReplicas}')" 2
eq "na-anti operator NotIn"    "$(jp deploy na-anti "{$NA.$R.nodeSelectorTerms[0].matchExpressions[0].operator}")" NotIn
eq "na-anti pods only on $W2"  "$(nodes_of app=na-anti)" $W2

eq "na-pref replicas"          "$(jp deploy na-pref '{.spec.replicas}')" 6
eq "na-pref ready"             "$(jp deploy na-pref '{.status.readyReplicas}')" 6
eq "na-pref has required rule" "$(jp deploy na-pref "{$NA.$R.nodeSelectorTerms[0].matchExpressions[0].key}")" storage
eq "na-pref weights"           "$(jp deploy na-pref "{$NA.$P[*].weight}" | tr ' ' '\n' | sort -n | tr '\n' ' ')" "5 10 "
eq "na-pref weight 10 -> ssd"  "$(jp deploy na-pref "{$NA.$P[?(@.weight==10)].preference.matchExpressions[0].values[0]}")" ssd
eq "na-pref weight 5 -> hdd"   "$(jp deploy na-pref "{$NA.$P[?(@.weight==5)].preference.matchExpressions[0].values[0]}")" hdd
eq "na-pref more pods on $W1 than $W2" "$([[ $(count_on app=na-pref $W1) -gt $(count_on app=na-pref $W2) ]] && echo yes || echo "no ($(count_on app=na-pref $W1) vs $(count_on app=na-pref $W2))")" yes

eq "retro nodeSelector tier=web" "$(jp deploy retro '{.spec.template.spec.nodeSelector.tier}')" web
eq "retro 1 Running"           "$(kubectl get pods -l app=retro --field-selector=status.phase=Running -o name 2>/dev/null | wc -l | tr -d ' ')" 1
eq "retro 1 Pending"           "$(kubectl get pods -l app=retro --field-selector=status.phase=Pending -o name 2>/dev/null | wc -l | tr -d ' ')" 1

echo
echo "Reminder: remove the node labels when done (see exercise.md)."
summary
