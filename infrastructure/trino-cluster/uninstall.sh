#!/usr/bin/env bash
# Remove Trino clusters: ./uninstall.sh (adhoc and etl) or ./uninstall.sh etl
set -euo pipefail

NAMESPACE="${NAMESPACE:-trino}"

clusters=("$@")
[[ ${#clusters[@]} -gt 0 ]] || clusters=(adhoc etl)

for cluster in "${clusters[@]}"; do
  echo "==> Uninstalling Trino cluster '${cluster}'"
  helm uninstall "trino-${cluster}" --namespace "$NAMESPACE" --ignore-not-found --wait
done
