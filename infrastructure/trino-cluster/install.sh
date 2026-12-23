#!/usr/bin/env bash
# Install or upgrade Trino clusters with the official Helm chart.
#
#   ./install.sh            # clusters "adhoc" and "etl"
#   ./install.sh etl        # only the clusters named
#
# Each cluster <name> uses values/common.yaml + values/<name>.yaml and creates
# Deployments trino-<name>-coordinator / trino-<name>-worker and the
# coordinator Service trino-<name>:8080.
set -euo pipefail

NAMESPACE="${NAMESPACE:-trino}"
CHART_VERSION="1.42.2" # Trino 480
DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

clusters=("$@")
[[ ${#clusters[@]} -gt 0 ]] || clusters=(adhoc etl)

helm repo add trino https://trinodb.github.io/charts --force-update >/dev/null

for cluster in "${clusters[@]}"; do
  echo "==> Installing Trino cluster '${cluster}' in namespace ${NAMESPACE}"
  helm upgrade --install "trino-${cluster}" trino/trino \
    --version "$CHART_VERSION" \
    --namespace "$NAMESPACE" --create-namespace \
    --values "${DIR}/values/common.yaml" \
    --values "${DIR}/values/${cluster}.yaml" \
    --set-string "fullnameOverride=trino-${cluster}" \
    --wait --timeout 10m
done

kubectl get pods,svc -n "$NAMESPACE" -l app.kubernetes.io/name=trino
