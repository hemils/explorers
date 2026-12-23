#!/usr/bin/env bash
# Send queries through Trino Gateway and check which Trino cluster ran each one.
# Uses the Trino CLI inside the adhoc coordinator Pod, so only kubectl is needed.
set -euo pipefail

NAMESPACE="${NAMESPACE:-trino}"
GATEWAY="http://trino-gateway:8080"
failures=0

trino() { # trino <cluster> <cli args...>: run the Trino CLI in that cluster's coordinator
  local cluster="$1"; shift
  kubectl exec -n "$NAMESPACE" "deploy/trino-${cluster}-coordinator" -c trino-coordinator -- trino "$@"
}

check() { # check <expected cluster> <extra CLI args...>
  local expected="$1"; shift
  local marker="smoke_$RANDOM$RANDOM" ran_on="none" cluster
  # Retry while Gateway's health check marks the backends healthy.
  for _ in $(seq 1 24); do
    trino adhoc --server "$GATEWAY" "$@" --execute "SELECT '${marker}'" >/dev/null 2>&1 && break
    sleep 5
  done
  for cluster in adhoc etl; do
    if [[ "$(trino "$cluster" --output-format TSV --execute \
      "SELECT count(*) FROM system.runtime.queries WHERE query = 'SELECT ''${marker}'''")" -gt 0 ]]; then
      ran_on="$cluster"
    fi
  done
  if [[ "$ran_on" == "$expected" ]]; then
    echo "PASS  ${*:-(no flags)} -> ${ran_on}"
  else
    echo "FAIL  ${*:-(no flags)} -> ${ran_on}, expected ${expected}"
    failures=$((failures + 1))
  fi
}

check adhoc
check etl --client-tags etl
check etl --source airflow

[[ $failures -eq 0 ]] || { echo "${failures} check(s) failed"; exit 1; }
echo "All routing checks passed."
