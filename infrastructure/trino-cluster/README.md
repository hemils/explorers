# Trino clusters on Kubernetes

Deploys Trino clusters with the official
[`trino/trino` Helm chart](https://trinodb.github.io/charts) (chart `1.42.2`,
Trino `480`). Each cluster is its own Helm release, so you can size and upgrade
clusters on their own.

| Cluster | Coordinator Service | Purpose |
|---------|---------------------|---------|
| `adhoc` | `trino-adhoc:8080` | interactive / BI queries |
| `etl`   | `trino-etl:8080`   | scheduled / batch workloads |

Each cluster runs one coordinator Pod and one worker Pod, with the `tpch`,
`tpcds` and `memory` catalogs, so it needs no external storage.

## Files

| File | Purpose |
|------|---------|
| [values/common.yaml](values/common.yaml) | Settings shared by every cluster: image, catalogs, JVM heap, resources |
| [values/adhoc.yaml](values/adhoc.yaml), [values/etl.yaml](values/etl.yaml) | Per-cluster overrides |
| [install.sh](install.sh) / [uninstall.sh](uninstall.sh) | Install, upgrade or remove clusters |

## Install

```sh
./install.sh          # adhoc and etl
./install.sh etl      # only etl
```

For each cluster this runs:

```sh
helm upgrade --install trino-etl trino/trino --version 1.42.2 \
  --namespace trino --create-namespace \
  -f values/common.yaml -f values/etl.yaml \
  --set-string fullnameOverride=trino-etl \
  --wait --timeout 10m
```

To query a cluster directly, bypassing the Gateway:

```sh
kubectl port-forward -n trino svc/trino-etl 8081:8080
trino --server http://localhost:8081 --execute 'SELECT count(*) FROM tpch.tiny.nation'
```

## Add a cluster

Create `values/<name>.yaml` (copy `etl.yaml`) and run `./install.sh <name>`.
To route to it through the Gateway, add it to
[../trino-gateway/backends.yaml](../trino-gateway/backends.yaml).

## Sizing notes

* The chart's default JVM heap is `8G`. Here it is `2G` inside a `2560Mi`
  container. Raise both together, and keep about 20–25% of the container for
  memory outside the heap.
* `query.maxMemoryPerNode` has to fit within the heap minus Trino's 30% heap
  headroom. `query.maxMemory` is the cluster-wide limit for a single query.
* Scale workers with `server.workers`.

## Production hardening (not enabled here)

* **Authentication and TLS:** set `server.config.authenticationType`
  (`PASSWORD`, `OAUTH2`, `JWT`) and `server.config.https`.
* **Access control:** set `accessControl` (file-based rules or OPA).
* **Lakehouse catalogs:** add Iceberg, Delta Lake or Hive catalogs under
  `catalogs`. Load credentials from a Secret with `envFrom` and `${ENV:VAR}`.
* **Graceful shutdown:** set `worker.gracefulShutdown` so workers drain
  running queries during rollouts.
