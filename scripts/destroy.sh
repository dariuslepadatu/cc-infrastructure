#!/usr/bin/env bash
set -euo pipefail

NAMESPACE="${NAMESPACE:-cc}"
RELEASE="${RELEASE:-cc-stack}"

echo "Uninstalling Helm release '$RELEASE' from namespace '$NAMESPACE'..."
helm uninstall "$RELEASE" -n "$NAMESPACE" || true

# delete namespace
if kubectl get ns "$NAMESPACE" >/dev/null 2>&1; then
  echo "Deleting namespace '$NAMESPACE' (async)..."
  kubectl delete namespace "$NAMESPACE" --wait=false >/dev/null 2>&1 || true
fi

echo "Done. Removed release '$RELEASE' from namespace '$NAMESPACE'."
