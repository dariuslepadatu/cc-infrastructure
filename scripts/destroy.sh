#!/usr/bin/env bash
set -euo pipefail

NAMESPACE="${NAMESPACE:-cc}"
RELEASE="${RELEASE:-cc-stack}"

helm uninstall "$RELEASE" -n "$NAMESPACE" || true
kubectl delete namespace "$NAMESPACE" --wait=false >/dev/null 2>&1 || true

echo "Removed release $RELEASE from namespace $NAMESPACE"
