#!/usr/bin/env bash
set -euo pipefail

echo "== Namespace cc =="
kubectl get ns cc || true

echo "== Pods =="
kubectl -n cc get pods -o wide || true

echo "== Services =="
kubectl -n cc get svc || true

echo "== HPA =="
kubectl -n cc get hpa || true

echo "== Prometheus Operator CRDs presence check =="
kubectl get crd | grep -E 'servicemonitors|prometheuses|alertmanagers' || true
