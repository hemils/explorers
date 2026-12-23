#!/usr/bin/env bash
# Install or upgrade Trino Gateway, its PostgreSQL database, routing rules and
# backend registrations. Install the Trino clusters first (../trino-cluster).
set -euo pipefail

NAMESPACE="${NAMESPACE:-trino}"
CHART_VERSION="1.21.0" # Trino Gateway 21
DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

kubectl get namespace "$NAMESPACE" >/dev/null 2>&1 || kubectl create namespace "$NAMESPACE"

# Database credentials, created once with a random password.
if ! kubectl get secret trino-gateway-db -n "$NAMESPACE" >/dev/null 2>&1; then
  kubectl create secret generic trino-gateway-db -n "$NAMESPACE" \
    --from-literal=POSTGRES_USER=gateway \
    --from-literal=POSTGRES_DB=gateway \
    --from-literal=POSTGRES_PASSWORD="$(openssl rand -hex 24)"
fi

echo "==> PostgreSQL"
kubectl apply -n "$NAMESPACE" -f "${DIR}/postgres.yaml"
kubectl rollout status statefulset/trino-gateway-postgres -n "$NAMESPACE" --timeout=5m

echo "==> Trino Gateway"
kubectl apply -n "$NAMESPACE" -f "${DIR}/routing-rules.yaml"
helm repo add trino https://trinodb.github.io/charts --force-update >/dev/null
# The rules checksum annotation restarts Gateway whenever routing-rules.yaml changes.
helm upgrade --install trino-gateway trino/trino-gateway \
  --version "$CHART_VERSION" \
  --namespace "$NAMESPACE" \
  --values "${DIR}/values.yaml" \
  --set-string "podAnnotations.checksum/routing-rules=$(openssl dgst -sha256 -r "${DIR}/routing-rules.yaml" | cut -c1-16)" \
  --wait --timeout 10m

echo "==> Registering backends"
kubectl apply -n "$NAMESPACE" -f "${DIR}/backends.yaml"
kubectl delete job trino-gateway-register-backends -n "$NAMESPACE" --ignore-not-found
kubectl apply -n "$NAMESPACE" -f "${DIR}/register-backends-job.yaml"
kubectl wait job/trino-gateway-register-backends -n "$NAMESPACE" --for=condition=complete --timeout=5m
kubectl logs job/trino-gateway-register-backends -n "$NAMESPACE" | tail -n 1

echo "==> Done. Reach Gateway with: kubectl port-forward -n ${NAMESPACE} svc/trino-gateway 8080:8080"
