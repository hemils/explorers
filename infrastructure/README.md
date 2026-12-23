# Trino + Trino Gateway on Kubernetes

Two [Trino](https://trino.io) clusters behind
[Trino Gateway](https://trinodb.github.io/trino-gateway/), deployed with the
official Helm charts. Each folder is a self-contained module with its own
install and uninstall scripts:

| Folder | What it deploys |
|--------|-----------------|
| [trino-cluster/](trino-cluster/README.md) | Trino clusters `adhoc` and `etl` (chart `trino/trino` 1.42.2, Trino 480) |
| [trino-gateway/](trino-gateway/README.md) | Trino Gateway (chart `trino/trino-gateway` 1.21.0), its PostgreSQL database, routing rules and backend registration |

```
client ──▶ trino-gateway:8080 ──┬── group adhoc (default) ──▶ trino-adhoc   (coordinator + worker)
            │                   └── group etl (rules)     ──▶ trino-etl     (coordinator + worker)
            └── trino-gateway-postgres (backends, query history)
```

## Quick start

You need `kubectl`, `helm` and `openssl`. For a local cluster you also need
`kind` and Docker, with about 4 CPUs and 12 GiB of memory available to Docker.

```sh
kind create cluster --name trino          # or use any existing cluster

./trino-cluster/install.sh                # Trino clusters adhoc + etl
./trino-gateway/install.sh                # Gateway in front of them
./trino-gateway/smoke-test.sh             # check routing end to end
```

The smoke test prints:

```
PASS  (no flags) -> adhoc
PASS  --client-tags etl -> etl
PASS  --source airflow -> etl
All routing checks passed.
```

Query through the Gateway from your machine:

```sh
kubectl port-forward -n trino svc/trino-gateway 8080:8080
trino --server http://localhost:8080 --execute 'SELECT count(*) FROM tpch.tiny.nation'                     # -> adhoc
trino --server http://localhost:8080 --client-tags etl --execute 'SELECT count(*) FROM tpch.tiny.nation'   # -> etl
```

The Gateway web UI is at <http://localhost:8080>.

## Tear down

```sh
./trino-gateway/uninstall.sh
./trino-cluster/uninstall.sh
kind delete cluster --name trino
```

All scripts deploy to namespace `trino`. Set `NAMESPACE=<name>` to use a
different one.

This is a proof-of-concept setup: plain HTTP, and no authentication on Trino or
on the Gateway admin API. See "Production hardening" in each folder's README.
