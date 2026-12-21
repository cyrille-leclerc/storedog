# Upstream OpenTelemetry migration dry run: Storedog on Rancher Desktop k3s

> **Debug data, not part of the change.** Captures and diffs of the dry run and the rollout, kept as evidence for the
> review and as feedback on the guide. Nothing in Storedog reads this folder. `.gitattributes` marks it as generated,
> so GitHub collapses its diffs.

Dry run of the guide `ADAPT-EXISTING-CONFIG.md` of DataDog/opentelemetry-examples at `e82050a9` (head of
DataDog/opentelemetry-examples#624, stacked on #622), followed by a coding agent with the prompt of "Instructions for
coding agents", with upstream OpenTelemetry for every component: the upstream OpenTelemetry SDKs, the upstream
OpenTelemetry Collector Contrib with the export to Datadog's OTLP intake, and no Datadog Agent, as the user chose.

- Cluster: `rancher-desktop` context, one k3s v1.37.3 node `lima-rancher-desktop`, arm64, Docker runtime
- Datadog: site `datadoghq.eu`, cluster name `storedog-k8s`, env `storedog-upstream`
- Versions: OpenTelemetry Kube Stack Helm chart 0.29.0, upstream OpenTelemetry Collector Contrib 0.166.0,
  OpenTelemetry Operator injection images: Java agent 2.34.0, Python 0.67b1, Node.js from `upstream/values.yaml`;
  OpenTelemetry Ruby SDK 1.10.0, OTLP exporter 0.32.0, `opentelemetry-instrumentation-all` 0.85.0; `nginx:1.28.0-otel`;
  cert-manager v1.21.3. Baseline: Datadog Operator chart 2.33.0, Datadog Agent 7.x from the Datadog Operator default

Findings about the guide: [`skill-findings.md`](skill-findings.md). Checks: [`verify/verify-results.md`](verify/verify-results.md).

## Folder map

| Path | Content |
|---|---|
| `env.sh` | The `envsubst` variables used to render the manifests on this cluster. The migrated images use `SD_TAG=otel` |
| `rollout-times.env` | The rollout time of each workload, and of the Datadog Agent removal |
| `curl-traffic.yaml` | The traffic generator, in place of `puppeteer` (local deviation) |
| `before/cluster/` | The cluster before the migration: inventory (step 2 of the guide), the Storedog Deployments, StatefulSets, Services, and ConfigMaps, the `DatadogAgent`, the names of the Secrets, and `process-env.txt`, the command and `DD_*` variables of each process |
| `before/repo-rendered/` | The manifests of `main` rendered with `env.sh`, without the Secrets |
| `after/opentelemetry-kube-stack-rendered.yaml` | `helm template` of chart 0.29.0 with `upstream/values.yaml` and `k8s-manifests/opentelemetry/values.yaml` |
| `after/collector-configs/` | The configuration of the `daemon` and `cluster` OpenTelemetry Collectors, from their `OpenTelemetryCollector` resources |
| `after/cluster/` | The `Instrumentation`, the Storedog resources, the inventory, and `process-env.txt` after the rollout |
| `after/storedog-app-rendered/` | The migrated manifests rendered with `env.sh` and `SD_TAG=otel`, without the Secrets |
| `diff/branch-source.diff` | The source changes of the branch, outside this folder |
| `diff/before-vs-after-rendered.diff` | The rendered manifests before and after |
| `reference/upstream-values.yaml` | `upstream/values.yaml` of DataDog/opentelemetry-examples at `e82050a9` |

## Baseline

Storedog `main` (`a5a1a794`), with the Datadog SDKs and the Datadog Agent of `k8s-manifests/datadog/datadog-agent.yaml`,
deployed by this dry run on an empty cluster. APM in Datadog before the migration, by Datadog APM operation name:

| Service | Datadog SDK | Entry Datadog APM operation names |
|---|---|---|
| `service-proxy` | `nginx-datadog` module | `nginx.request` |
| `store-frontend-api` | `dd-trace` 6.23.0 | `web.request`, `next.request`, `http.request` |
| `store-discounts` | `ddtrace` 4.16.1 | `flask.request`, `postgres.query` |
| `store-backend` | `datadog` gem 2.42.0 | `rack.request`, `rails.action_controller`, `postgres.query`, `pg.exec.*` |
| `store-worker` | `datadog` gem 2.42.0 | `sidekiq.job_fetch`, `sidekiq.heartbeat`, `redis.command` |
| `store-ads` | `dd-java-agent` 1.69.1 | none in Datadog at first: the agent detected the Datadog Agent socket but sent to `localhost:8126` and dropped every trace; a restart fixed it (pre-existing, environment) |

After the migration, every service reports `http.server.request` and the RED metrics `trace.http.server.request.*`.

## Local deviations from the repository, on the cluster only

- `service-proxy` runs with `hostNetwork: false` (patched in place): port 80 of the node is taken by the Traefik
  LoadBalancer of k3s.
- `puppeteer` isn't deployed: its image is amd64 only. `curl-traffic.yaml` sends the traffic instead.
- The `DatadogAgent` of the baseline used `site: datadoghq.eu`, where `k8s-manifests/datadog/datadog-agent.yaml`
  hardcodes `datadoghq.com`.
- `frontend`: liveness probe delay 900 s and probe timeouts 120 s (patched in place, before and after the migration):
  on this node, `next build` at each start outlasts the probes, and the pod restarted in a loop in the baseline.
- `cluster-setup/` isn't applied: k3s already has the `local-path` StorageClass.
- Images are built locally for arm64 as `storedog-local/<service>:dev` (baseline) and `:otel` (migration); `postgres`
  is unchanged and retagged.
- The OpenTelemetry Collectors were installed with `deployment.environment.name: storedog-upstream` in the overlay
  values, which the README's `--set-string` from `DD_ENV` now does.
- The Datadog API key Secret was copied from the baseline's `default/datadog-secret` with the guide's `jq` command,
  without decoding it.
