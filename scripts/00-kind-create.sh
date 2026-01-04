#!/usr/bin/env bash
set -euo pipefail


SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd -- "${SCRIPT_DIR}/.." && pwd)"

MON_RELEASE="monitoring"
MON_NAMESPACE="monitoring"

APP_NAMESPACE="cc"
KAFKA_RELEASE="kafka"

KAFKA_VALUES_FILE="${PROJECT_ROOT}/kafka-values.yaml"


command -v helm >/dev/null 2>&1 || { echo "ERROR: helm not found"; exit 1; }
command -v kubectl >/dev/null 2>&1 || { echo "ERROR: kubectl not found"; exit 1; }

[ -f "${KAFKA_VALUES_FILE}" ] || {
  echo "ERROR: Missing ${KAFKA_VALUES_FILE}"
  exit 1
}

echo "Using kubectl context: $(kubectl config current-context)"
kubectl get nodes >/dev/null

echo "Adding Helm repositories"
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts 2>/dev/null || true
helm repo add grafana https://grafana.github.io/helm-charts 2>/dev/null || true
helm repo add bitnami https://charts.bitnami.com/bitnami 2>/dev/null || true
helm repo update

echo "Ensuring namespaces"
kubectl create namespace "${MON_NAMESPACE}" 2>/dev/null || true
kubectl create namespace "${APP_NAMESPACE}" 2>/dev/null || true


echo "Installing / upgrading kube-prometheus-stack"
helm upgrade --install "${MON_RELEASE}" prometheus-community/kube-prometheus-stack \
  -n "${MON_NAMESPACE}" \
  --wait \
  --timeout 20m

echo "Verifying ServiceMonitor CRD"
kubectl get crd servicemonitors.monitoring.coreos.com >/dev/null


echo "Installing / upgrading Kafka (Bitnami) in namespace ${APP_NAMESPACE}"

set +e
helm upgrade --install "${KAFKA_RELEASE}" bitnami/kafka \
  -n "${APP_NAMESPACE}" \
  -f "${KAFKA_VALUES_FILE}" \
  --wait \
  --timeout 20m
RC=$?
set -e

if [ $RC -ne 0 ]; then
  echo ""
  echo "Kafka install FAILED – diagnostics"
  echo "---------------------------------"
  helm status "${KAFKA_RELEASE}" -n "${APP_NAMESPACE}" || true
  echo ""
  kubectl get pods -n "${APP_NAMESPACE}" -o wide | grep -i kafka || true
  echo ""
  kubectl describe pods -n "${APP_NAMESPACE}" | sed -n '1,200p' || true
  exit $RC
fi


echo ""
echo "Kafka pods:"
kubectl get pods -n "${APP_NAMESPACE}" | grep -i kafka || true

echo ""
echo "Kafka services:"
kubectl get svc -n "${APP_NAMESPACE}" | grep -i kafka || true

echo ""
echo "=============================================="
echo "Infrastructure bootstrap COMPLETED"
echo ""
echo "Namespaces:"
echo "  - ${MON_NAMESPACE}  (Prometheus / Grafana)"
echo "  - ${APP_NAMESPACE}  (Kafka + applications)"
echo ""
echo "Kafka bootstrap server for apps:"
echo "  kafka:9092"
echo "=============================================="
