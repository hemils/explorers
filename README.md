# techhuddle
Repository to implement pocs for various tools and technologies

## Contents

| Path | What it is |
|------|------------|
| [infrastructure/](infrastructure/README.md) | Trino clusters behind Trino Gateway on Kubernetes (Helm + kind), with routing rules and an end-to-end smoke test |
| [infrastructure/trino-cluster/](infrastructure/trino-cluster/README.md) | Trino clusters deployed with the official Helm chart |
| [infrastructure/trino-gateway/](infrastructure/trino-gateway/README.md) | Trino Gateway, its PostgreSQL database, routing rules and backend registration |
