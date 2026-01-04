#!/usr/bin/env bash
set -euo pipefail

# CONFIG
NAMESPACE="${NAMESPACE:-cc}"
RELEASE="${RELEASE:-cc-stack}"
CHART_DIR="${CHART_DIR:-helm/cc-stack}"

USE_KIND="${USE_KIND:-0}"
KIND_CLUSTER_NAME="${KIND_CLUSTER_NAME:-cc}"

BUILD_IMAGES="${BUILD_IMAGES:-0}"
LOAD_KIND_IMAGES="${LOAD_KIND_IMAGES:-0}"

SERVICES_DIR="${SERVICES_DIR:-../}"

IMAGES=(
  "cc-identity-service"
  "cc-business-logic"
  "cc-consumer"
  "cc-database-manager"
)

# Ports we expect to be reachable on localhost when using Kind
REQUIRED_HOST_PORTS=(30030 30081 30085 30090 30010 30020 30100 30300)

# PRECHECKS
for cmd in kubectl helm; do
  command -v "$cmd" >/dev/null 2>&1 || { echo "ERROR: missing $cmd"; exit 1; }
done

if [ "$USE_KIND" = "1" ]; then
  for cmd in docker kind; do
    command -v "$cmd" >/dev/null 2>&1 || { echo "ERROR: missing $cmd"; exit 1; }
  done
fi

kind_control_plane_container() {
  # Kind names the node container: <cluster-name>-control-plane
  echo "${KIND_CLUSTER_NAME}-control-plane"
}

kind_ports_mapped_ok() {
  local container
  container="$(kind_control_plane_container)"

  # If container doesn't exist yet, mappings are not OK
  if ! docker inspect "$container" >/dev/null 2>&1; then
    return 1
  fi

  # Check each required host port is published by the container
  for p in "${REQUIRED_HOST_PORTS[@]}"; do
    # docker port returns non-zero if not published
    if ! docker port "$container" "$p/tcp" >/dev/null 2>&1; then
      return 1
    fi
  done
  return 0
}

create_kind_cluster_with_mappings() {
  cat <<EOF | kind create cluster --name "$KIND_CLUSTER_NAME" --config=-
kind: Cluster
apiVersion: kind.x-k8s.io/v1alpha4
nodes:
- role: control-plane
  extraPortMappings:
  - containerPort: 30030
    hostPort: 30030
  - containerPort: 30081
    hostPort: 30081
  - containerPort: 30085
    hostPort: 30085
  - containerPort: 30090
    hostPort: 30090
  - containerPort: 30010
    hostPort: 30010
  - containerPort: 30020
    hostPort: 30020
  - containerPort: 30100
    hostPort: 30100
  - containerPort: 30300
    hostPort: 30300
EOF
}

# KIND (optional) - ensure mappings exist
if [ "$USE_KIND" = "1" ]; then
  if kind get clusters | grep -qx "$KIND_CLUSTER_NAME"; then
    # cluster exists; ensure mappings are present
    if ! kind_ports_mapped_ok; then
      echo "Kind cluster '$KIND_CLUSTER_NAME' exists but required port mappings are missing."
      echo "Recreating Kind cluster to enable localhost NodePorts (this will DELETE the existing kind cluster)."
      kind delete cluster --name "$KIND_CLUSTER_NAME"
      create_kind_cluster_with_mappings
    fi
  else
    create_kind_cluster_with_mappings
  fi

  # Ensure kubectl context points to this kind cluster
  kubectl config use-context "kind-${KIND_CLUSTER_NAME}" >/dev/null 2>&1 || true
fi

# METRICS SERVER (for HPA)
if ! kubectl get deploy metrics-server -n kube-system >/dev/null 2>&1; then
  kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml
  kubectl -n kube-system patch deployment metrics-server \
    --type='json' \
    -p='[
      {"op":"add","path":"/spec/template/spec/containers/0/args/-","value":"--kubelet-insecure-tls"},
      {"op":"add","path":"/spec/template/spec/containers/0/args/-","value":"--kubelet-preferred-address-types=InternalIP,ExternalIP,Hostname"}
    ]' || true
fi

# BUILD IMAGES (optional)
if [ "$BUILD_IMAGES" = "1" ]; then
  for img in "${IMAGES[@]}"; do
    if [ -f "${SERVICES_DIR}/${img}/Dockerfile" ]; then
      echo "Building ${img}:latest"
      docker build -t "${img}:latest" "${SERVICES_DIR}/${img}"
    else
      echo "WARN: ${SERVICES_DIR}/${img}/Dockerfile not found, skipping ${img}"
    fi
  done
fi

# LOAD IMAGES INTO KIND (optional)
if [ "$USE_KIND" = "1" ] && [ "$LOAD_KIND_IMAGES" = "1" ]; then
  for img in "${IMAGES[@]}"; do
    if docker image inspect "${img}:latest" >/dev/null 2>&1; then
      echo "Loading ${img}:latest into kind/${KIND_CLUSTER_NAME}"
      kind load docker-image "${img}:latest" --name "$KIND_CLUSTER_NAME"
    else
      echo "WARN: image ${img}:latest not found locally, skipping kind load"
    fi
  done
fi

# HELM (repos + deps + deploy)
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts >/dev/null 2>&1 || true
helm repo add grafana https://grafana.github.io/helm-charts >/dev/null 2>&1 || true
helm repo add bitnami https://charts.bitnami.com/bitnami >/dev/null 2>&1 || true
helm repo update >/dev/null

pushd "$CHART_DIR" >/dev/null
helm dependency update
helm upgrade --install "$RELEASE" . -n "$NAMESPACE" --create-namespace
popd >/dev/null

echo ""
echo "Done."
echo "Namespace: $NAMESPACE"
echo "Grafana   : http://localhost:30030 (admin/admin)"
echo "pgAdmin   : http://localhost:30081"
echo "Kafka UI  : http://localhost:30085"
echo "Portainer : http://localhost:30090"
