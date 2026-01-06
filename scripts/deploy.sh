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

# REPO LOCATIONS
IDENTITY_REPO_DIR="${IDENTITY_REPO_DIR:?Set IDENTITY_REPO_DIR}"
BUSINESS_REPO_DIR="${BUSINESS_REPO_DIR:?Set BUSINESS_REPO_DIR}"
CONSUMER_REPO_DIR="${CONSUMER_REPO_DIR:?Set CONSUMER_REPO_DIR}"
FRONTEND_REPO_DIR="${FRONTEND_REPO_DIR:?Set FRONTEND_REPO_DIR}"


# IMAGE TAGS
IDENTITY_IMAGE="cc-identity-service:latest"
BUSINESS_IMAGE="cc-business-logic:latest"
CONSUMER_IMAGE="cc-consumer:latest"
FRONTEND_IMAGE="cc-frontend:latest"

# NodePorts exposed in values.yaml
REQUIRED_HOST_PORTS=(30030 30081 30085 30090 30010 30020 30300 30011 30040)


# PRECHECKS
for cmd in kubectl helm docker; do
  command -v "$cmd" >/dev/null 2>&1 || { echo "ERROR: missing $cmd"; exit 1; }
done

if [ "$USE_KIND" = "1" ]; then
  command -v kind >/dev/null 2>&1 || { echo "ERROR: missing kind"; exit 1; }
fi

echo "kubectl context: $(kubectl config current-context 2>/dev/null || echo '<none>')"


# KIND HELPERS

kind_control_plane_container() {
  echo "${KIND_CLUSTER_NAME}-control-plane"
}

kind_ports_mapped_ok() {
  local container
  container="$(kind_control_plane_container)"
  docker inspect "$container" >/dev/null 2>&1 || return 1
  for p in "${REQUIRED_HOST_PORTS[@]}"; do
    docker port "$container" "$p/tcp" >/dev/null 2>&1 || return 1
  done
  return 0
}

create_kind_cluster_with_mappings() {
  echo "Creating kind cluster '$KIND_CLUSTER_NAME' with NodePort mappings..."
  cat <<EOF | kind create cluster --name "$KIND_CLUSTER_NAME" --config=-
kind: Cluster
apiVersion: kind.x-k8s.io/v1alpha4
nodes:
- role: control-plane
  extraPortMappings:
$(for p in "${REQUIRED_HOST_PORTS[@]}"; do
    cat <<EOM
  - containerPort: ${p}
    hostPort: ${p}
    protocol: TCP
EOM
  done)
EOF
}


# KIND SETUP
if [ "$USE_KIND" = "1" ]; then
  if kind get clusters | grep -qx "$KIND_CLUSTER_NAME"; then
    if ! kind_ports_mapped_ok; then
      kind delete cluster --name "$KIND_CLUSTER_NAME"
      create_kind_cluster_with_mappings
    fi
  else
    create_kind_cluster_with_mappings
  fi
  kubectl config use-context "kind-${KIND_CLUSTER_NAME}" >/dev/null
fi


# METRICS SERVER (HPA)
if ! kubectl get deploy metrics-server -n kube-system >/dev/null 2>&1; then
  kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml
  kubectl -n kube-system patch deployment metrics-server \
    --type='json' \
    -p='[
      {"op":"add","path":"/spec/template/spec/containers/0/args/-","value":"--kubelet-insecure-tls"},
      {"op":"add","path":"/spec/template/spec/containers/0/args/-","value":"--kubelet-preferred-address-types=InternalIP,ExternalIP,Hostname"}
    ]' || true
fi

kubectl -n kube-system rollout status deploy/metrics-server --timeout=120s >/dev/null 2>&1 || true


# BUILD IMAGES
build_image() {
  local repo="$1"
  local image="$2"

  echo "Building $image from $repo"
  docker build -t "$image" "$repo"
}

if [ "$BUILD_IMAGES" = "1" ]; then
  build_image "$IDENTITY_REPO_DIR" "$IDENTITY_IMAGE"
  build_image "$BUSINESS_REPO_DIR" "$BUSINESS_IMAGE"
  build_image "$CONSUMER_REPO_DIR" "$CONSUMER_IMAGE"
  build_image "$FRONTEND_REPO_DIR" "$FRONTEND_IMAGE"
fi


# LOAD IMAGES INTO KIND
load_image() {
  local image="$1"
  kind load docker-image "$image" --name "$KIND_CLUSTER_NAME"
}

if [ "$USE_KIND" = "1" ] && [ "$LOAD_KIND_IMAGES" = "1" ]; then
  load_image "$IDENTITY_IMAGE"
  load_image "$BUSINESS_IMAGE"
  load_image "$CONSUMER_IMAGE"
  load_image "$FRONTEND_IMAGE"
fi

# HELM DEPLOY
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts >/dev/null 2>&1 || true
helm repo add grafana https://grafana.github.io/helm-charts >/dev/null 2>&1 || true
helm repo add bitnami https://charts.bitnami.com/bitnami >/dev/null 2>&1 || true
helm repo update >/dev/null

pushd "$CHART_DIR" >/dev/null
helm dependency update >/dev/null
helm upgrade --install "$RELEASE" . -n "$NAMESPACE" --create-namespace
popd >/dev/null


# OUTPUT

echo ""
echo "DEPLOY COMPLETE"
echo ""
echo "Frontend  : http://localhost:30040"
echo "Grafana   : http://localhost:30030 (admin/admin)"
echo "pgAdmin   : http://localhost:30081"
echo "Kafka UI  : http://localhost:30085"
echo "Portainer : http://localhost:30090"
echo "Keycloak  : http://localhost:30011"
echo ""
echo "Identity  : http://localhost:30010"
echo "Business  : http://localhost:30020"
echo "Consumer  : http://localhost:30300"
echo ""
echo "kubectl get pods -n $NAMESPACE"
