#!/usr/bin/env bash
set -euo pipefail

cat <<EOF
URLs (assuming kind extraPortMappings):
- PgAdmin:   http://localhost:32050
- Grafana:   http://localhost:30090
- Portainer: http://localhost:31000
- Keycloak:  http://localhost:32080

Example app NodePorts:
- business-logic: http://localhost:30080
- identity:       http://localhost:30200
- consumer:       http://localhost:30300

Grafana credentials (default from kube-prometheus-stack):
- user: admin
- pass: prom-operator
EOF
