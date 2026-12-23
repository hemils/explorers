# Trino Gateway on Kubernetes

Deploys [Trino Gateway](https://trinodb.github.io/trino-gateway/) with the
official [`trino/trino-gateway` Helm chart](https://trinodb.github.io/charts)
(chart `1.21.0`, Gateway `21`). It gives clients one endpoint in front of the
clusters in [../trino-cluster](../trino-cluster) and:

* routes each query to a **routing group** chosen by rules,
* sends traffic only to backends that pass **health checks**,
* lets you add, drain or remove clusters with no client changes,
* keeps **query history** and has a **web UI**.

## Files

| File | Purpose |
|------|---------|
| [values.yaml](values.yaml) | Gateway chart values: datastore, health checks, default routing group, routing rules mount |
| [postgres.yaml](postgres.yaml) | PostgreSQL StatefulSet + Service, the Gateway's database |
| [routing-rules.yaml](routing-rules.yaml) | ConfigMap with the routing rules |
| [backends.yaml](backends.yaml) | ConfigMap listing the Trino clusters to register |
| [register-backends-job.yaml](register-backends-job.yaml) | Job that registers those backends through the Gateway API |
| [install.sh](install.sh) / [uninstall.sh](uninstall.sh) | Install, upgrade or remove all of the above |
| [smoke-test.sh](smoke-test.sh) | Sends queries through Gateway and checks which cluster ran them |

## Install

Install the Trino clusters first, then:

```sh
./install.sh
./smoke-test.sh
```

`install.sh` is safe to re-run. It creates the Secret `trino-gateway-db` once,
with a random password. Gateway reads that Secret through `envFrom`, and
[values.yaml](values.yaml) refers to it as `${ENV:POSTGRES_PASSWORD}`, so the
password never appears in Git or in the Helm release.

## Backends

[backends.yaml](backends.yaml) maps each cluster to a routing group:

| Backend | Routing group | Proxies to |
|---------|---------------|------------|
| `adhoc` | `adhoc` | `http://trino-adhoc:8080` |
| `etl`   | `etl`   | `http://trino-etl:8080` |

Several backends can share one routing group. Gateway then balances queries
across the healthy ones, which is how you scale out or run blue/green upgrades.
You can also manage backends at runtime through the API, or from the UI:

```sh
kubectl port-forward -n trino svc/trino-gateway 8080:8080
curl -s http://localhost:8080/gateway/backend/all                       # list
curl -s -X POST http://localhost:8080/gateway/backend/deactivate/etl    # drain
curl -s -X POST http://localhost:8080/gateway/backend/activate/etl      # restore
```

## Routing rules

[routing-rules.yaml](routing-rules.yaml) holds MVEL rules that Gateway
evaluates against each request's HTTP headers:

| Rule | Matches | Group |
|------|---------|-------|
| `etl-by-client-tag` | `X-Trino-Client-Tags` contains `etl` (`trino --client-tags etl`) | `etl` |
| `etl-by-source` | `X-Trino-Source` contains `airflow` or `dbt` | `etl` |
| *(no match)* | | `adhoc` (`config.routing.defaultRoutingGroup`) |

To change the rules, edit the file and re-run `./install.sh`. The script
restarts Gateway whenever the file changes. A client can also choose a group
directly with the `X-Trino-Routing-Group` header.

## Uninstall

```sh
./uninstall.sh    # removes Gateway, PostgreSQL, its data volume and the Secret
```

## Production hardening (not enabled here)

* **TLS and ingress:** enable `ingress` in `values.yaml`, or terminate TLS at a
  load balancer.
* **Authentication:** configure Gateway `authentication` and `authorization`.
  As deployed, the admin API (`/gateway/backend/...`) is open to anyone who can
  reach the Service. Trino must still authenticate users itself.
* **Keep coordinators private:** a client that talks to a coordinator directly
  bypasses the Gateway. Restrict coordinator Services with a NetworkPolicy, and
  strip `X-Trino-Routing-Group` at the ingress if users must not choose a
  cluster themselves.
* **High availability:** run `replicaCount: 2` or more, with a managed
  PostgreSQL.
