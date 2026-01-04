#!/usr/bin/env bash
set -euo pipefail

helm upgrade cc-stack helm/cc-stack --namespace cc
kubectl -n cc get pods
