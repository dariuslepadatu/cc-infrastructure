#!/usr/bin/env bash
set -euo pipefail

helm dependency update helm/cc-stack

helm upgrade --install cc-stack helm/cc-stack \
  --namespace cc --create-namespace

kubectl -n cc get pods
