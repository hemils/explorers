#!/usr/bin/env bash
# Remove Trino Gateway, its PostgreSQL database (including its data volume)
# and credentials. The Trino clusters are left alone.
set -euo pipefail

NAMESPACE="${NAMESPACE:-trino}"
DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

helm uninstall trino-gateway --namespace "$NAMESPACE" --ignore-not-found --wait
kubectl delete -n "$NAMESPACE" --ignore-not-found \
  -f "${DIR}/register-backends-job.yaml" \
  -f "${DIR}/backends.yaml" \
  -f "${DIR}/routing-rules.yaml" \
  -f "${DIR}/postgres.yaml"
kubectl delete -n "$NAMESPACE" --ignore-not-found \
  pvc/data-trino-gateway-postgres-0 secret/trino-gateway-db
