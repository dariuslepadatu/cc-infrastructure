#!/usr/bin/env bash
set -euo pipefail

helm uninstall cc-stack --namespace cc || true
kubectl delete namespace cc --ignore-not-found=true
