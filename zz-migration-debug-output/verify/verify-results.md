# Checks after the rollout

Checked on 2026-12-21, between 14:47 and 15:00 UTC, in Datadog (`datadoghq.eu`, `env:storedog-upstream`), with the
Datadog MCP server, and on the cluster with `kubectl`. Traffic: `curl-traffic.yaml`.

| Check | Result |
|---|---|
| OTLP endpoint from the `storedog` namespace, before the first workload (guide step 2) | `200` from `http://opentelemetry-kube-stack-daemon-collector.opentelemetry-operator-system.svc.cluster.local:4318/v1/traces` |
| One SDK per process, no `DD_*` variable in the manifests (S-14, S-15) | `after/cluster/process-env.txt`: `ads` runs `java -jar` with the upstream OpenTelemetry Java agent 2.34.0 from `JAVA_TOOL_OPTIONS`; `discounts` runs `flask run` with the Python image 0.67b1; `frontend` runs the Node.js SDK from `NODE_OPTIONS`; no `DD_*` variable except `DD_GIT_COMMIT_SHA` and `DD_GIT_REPOSITORY_URL`, empty, from the images' `ENV` |
| Host detector off in Java (#624) | `OTEL_JAVA_DISABLED_RESOURCE_PROVIDERS` set in `ads` from `instrumentation.java.env` |
| Server spans of the six services | `store-ads` `GET /ads`, `store-discounts` `GET /discount`, `store-frontend-api` `GET`, `store-backend` `GET` and controller names such as `Spree::Api::V2::Storefront::ProductsController#index` (after the Rack middleware fix, finding 2), `service-proxy` `GET /`, `GET /services/backend`. The 11 `GET /nginx_status` spans predate the `map $server_port` fix |
| Connected traces | Trace `be1490dead763dc78803c4154fbe73b4` (15:02 UTC): `service-proxy` → `store-frontend-api` → `service-proxy` → `store-backend` → PostgreSQL (`postgresql.query`) |
| APM RED metrics (C-16) | `trace.http.server.request.hits` by `service` and `version` for the six services, after the Datadog Agent removal |
| `version` of the spans | Attribute only, `N/A` when grouping spans by `version` (finding 8) |
| Logs, after the Datadog Agent removal | From the `daemon` OpenTelemetry Collector only (`dd.otlp.intake:logs`), with `service`, `env`, `version`, the Kubernetes tags, and `source:ruby` for `store-backend`; no host, as Known gaps says |
| Trace and log correlation | `store-backend` lograge lines: `trace_id` and `span_id` mapped to the reserved attributes. The trace of the checked log wasn't retained, so the link wasn't opened |
| Middleware metrics without the Datadog Agent (C-12) | `postgresql.backends` (`postgres-0`), `redis.clients.connected` (`redis-0`), `nginx.connections_current` (`service-proxy`) |
| Kubernetes and host metrics | Pod CPU by pod, `system.cpu.utilization` for `lima-rancher-desktop`, and `kubernetes_state.*` metrics |

## Not checked

- Sidekiq job spans of `store-worker`: the traffic doesn't enqueue jobs; only its PostgreSQL and Redis client spans
  were seen.
- Runtime metrics of the upstream SDKs in Datadog's runtime views.
- The Datadog APM service pages and the Software Catalog entries of the six services.
- Docker Compose: not migrated (see the pull request description).
