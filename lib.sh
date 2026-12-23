#!/usr/bin/env bash
# Shared helpers for check.sh scripts. Source this file; don't run it directly.

# Safety: this kubeconfig also holds other clusters (docker-desktop, EKS). Only run against kind-cka.
if [[ "$(kubectl config current-context 2>/dev/null)" != "kind-cka" ]]; then
  echo "Refusing to run: current context is '$(kubectl config current-context)', not kind-cka."
  echo "Fix with: kubectl config use-context kind-cka"
  exit 2
fi

# Safety: most checkers assume the default namespace. Day 14 sets ALLOW_NS=1 because it changes it on purpose.
NS_NOW="$(kubectl config view --minify -o jsonpath='{..namespace}' 2>/dev/null)"
if [[ -n "$NS_NOW" && "$NS_NOW" != "default" && -z "$ALLOW_NS" ]]; then
  echo "Refusing to run: your context's default namespace is '$NS_NOW', not default."
  echo "Fix with: kubectl config set-context --current --namespace=default"
  exit 2
fi

# Preflight (warn only): leftover node taints/labels from earlier days make pods sit Pending for confusing reasons.
# Days 15-17 set ALLOW_NODE_STATE=1 because they create node taints/labels on purpose.
if [[ -z "$ALLOW_NODE_STATE" ]]; then
  STALE_TAINTS="$(kubectl get nodes -o jsonpath='{range .items[*]}{.metadata.name}{" "}{range .spec.taints[*]}{.key}={.value}:{.effect}{" "}{end}{"\n"}{end}' 2>/dev/null | grep -v 'control-plane' | awk 'NF>1')"
  STALE_LABELS="$(kubectl get nodes -o json 2>/dev/null | python3 -c '
import json,sys
for n in json.load(sys.stdin)["items"]:
    extra=[k+"="+v for k,v in n["metadata"]["labels"].items() if "kubernetes.io" not in k]
    if extra: print(n["metadata"]["name"], *extra)
' 2>/dev/null)"
  if [[ -n "$STALE_TAINTS" || -n "$STALE_LABELS" ]]; then
    echo "⚠ Leftover node state from an earlier day (may leave pods Pending):"
    [[ -n "$STALE_TAINTS" ]] && echo "  taints:" && sed 's/^/    /' <<<"$STALE_TAINTS"
    [[ -n "$STALE_LABELS" ]] && echo "  labels:" && sed 's/^/    /' <<<"$STALE_LABELS"
    echo "  Remove with: kubectl taint nodes <node> <key>=<value>:<effect>-   /   kubectl label node <node> <key>-"
    echo
  fi
fi

PASS=0
FAIL=0

# jp <kind> <name> <jsonpath>  -> prints the field, empty if missing
jp() { kubectl get "$1" "$2" -o jsonpath="$3" 2>/dev/null; }

# jpn <namespace> <kind> <name> <jsonpath>
jpn() { kubectl get -n "$1" "$2" "$3" -o jsonpath="$4" 2>/dev/null; }

# eq <description> <actual> <expected>
eq() {
  if [[ "$2" == "$3" ]]; then
    echo "  ✔ $1"; PASS=$((PASS + 1))
  else
    echo "  ✘ $1 (got: '${2}', want: '${3}')"; FAIL=$((FAIL + 1))
  fi
}

# nonempty <description> <value>
nonempty() {
  if [[ -n "$2" ]]; then
    echo "  ✔ $1"; PASS=$((PASS + 1))
  else
    echo "  ✘ $1 (empty)"; FAIL=$((FAIL + 1))
  fi
}

# contains <description> <haystack> <needle>
contains() {
  if [[ "$2" == *"$3"* ]]; then
    echo "  ✔ $1"; PASS=$((PASS + 1))
  else
    echo "  ✘ $1 (missing '${3}')"; FAIL=$((FAIL + 1))
  fi
}

summary() {
  echo
  echo "Passed: $PASS  Failed: $FAIL"
  [[ $FAIL -eq 0 ]]
}
