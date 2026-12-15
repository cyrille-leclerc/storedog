# DDOT migration dry run: Storedog on Rancher Desktop k3s

> **Debug data, not part of the change.** Captures and diffs from the dry run and the rollout, kept as evidence for the
> review and as feedback on the `dd-apm` skill. Nothing in Storedog reads this folder: delete it before merging.
> `.gitattributes` marks it as generated, so GitHub collapses its diffs. It was named `out/` during the dry run.

Output of a dry run of the `dd-apm` skill (`k8s-otel/adapt-otel`, Steps 1 to 3) from
`agent-skills/dd-apm` on branch `chore/dd-apm-otel-bump-guide-rev` (commit `3364e30`, guide revision
`5c0005723a85606063b4a06e6a689883abe006d7`). **Nothing was applied to the cluster for the migration**: the changes are
on the branch `ddot-migration-dry-run` of this repository. Step 4 then rolled them out: see
[`verify/verify-results.md`](verify/verify-results.md).

- Cluster: `rancher-desktop` context, one k3s v1.36.3 node `lima-rancher-desktop`, arm64, Docker runtime
- Datadog: site `datadoghq.eu`, `DatadogAgent` `datadog` in `default`, cluster name `storedog-k8s`, env `storedog-k8s`
- Option chosen: C-14 level 1 "for APM only": a standalone daemon DDOT Collector (OpenTelemetry Kube Stack chart 0.29.0),
  with the Datadog Agent keeping the logs, the infrastructure metrics, and the middleware checks

> **Paths:** the dry run wrote the DDOT Deployments as copies under `k8s-manifests/opentelemetry/storedog-app/deployments/`.
> They were later applied to the original manifests in `k8s-manifests/storedog-app/deployments/` to ease the review.
> The captures below keep the original paths, including `out/` and the copies' header comment.

Findings about the skill and the guide, for the team: [`skill-findings.md`](skill-findings.md).

## Folder map

| Path | Content |
|---|---|
| `env.sh` | The `envsubst` variables used to render the manifests on this cluster |
| `before/cluster/` | What the cluster runs before the migration: Deployments, StatefulSets, Services, ConfigMaps, Pods, the `DatadogAgent` and its workloads, the Helm values of `datadog-operator`, and `runtime-state.md` (effective env of each process, SDK versions, memory, Agent checks, APM services and operation names in Datadog). Secrets aren't captured, only their names |
| `before/repo-rendered/` | The manifests of `main` rendered with `env.sh`: they reproduce the cluster (see `diff/repo-default-vs-cluster.diff`) |
| `after/opentelemetry-kube-stack-rendered.yaml` | `helm template` of chart 0.29.0 with `k8s-manifests/opentelemetry/values.yaml` |
| `after/collector-configs/` | The rendered configuration of the daemon DDOT Collector (the only `OpenTelemetryCollector`) |
| `after/storedog-app-rendered/` | The DDOT Deployments of `ads`, `frontend`, and `discounts`, rendered with `env.sh` and `SD_TAG=dev-ddot` |
| `diff/repo-default-vs-cluster.diff` | `kubectl diff` of `before/repo-rendered/`: only the two local deviations below |
| `diff/ddot-deployments-vs-cluster.diff` | `kubectl diff` (server-side, read-only) of the DDOT Deployments against the cluster |
| `diff/default-vs-ddot-deployments-rendered.diff` | The DDOT Deployments against the default ones, both rendered |
| `diff/collector-values-vs-reference.diff` | `k8s-manifests/opentelemetry/values.yaml` against Datadog's reference values |
| `diff/branch-source.diff` | The source changes of the branch, outside `zz-migration-debug-output/` |
| `reference/` | Datadog's reference `values.yaml` and `datadog-agent.yaml` at the guide revision |

## Local deviations from the repository, on the cluster only

- `service-proxy` runs with `hostNetwork: false` (patched in place): port 80 of the node is taken by the Traefik
  LoadBalancer of k3s. Open the store with `kubectl port-forward -n storedog svc/service-proxy 8080:80`.
- `puppeteer` is scaled to 0, with a 2Gi `ephemeral-storage` limit patched in: its base image is amd64 only, Chrome
  crashes under QEMU on this arm64 node and writes a core dump per crash, about 19 GB in an hour, which put the node
  under `DiskPressure`. A `curl-traffic` Deployment in `fake-traffic` sends the traffic instead.
- The `DatadogAgent` uses `site: datadoghq.eu` (the `.env` of this repository), where
  `k8s-manifests/datadog/datadog-agent.yaml` hardcodes `datadoghq.com`.
- Images are built locally for arm64 as `storedog-local/<service>:dev` (the published images are amd64 only).

## Inventory (Step 1)

| Application | Language and runtime | Starting point | Activation | Providers registered in code | Destinations |
|---|---|---|---|---|---|
| `ads` (`store-ads`) | Java 17.0.21, Spring Boot 4.1.1, Alpine | Datadog SDK: `dd-java-agent` 1.69.1, unpinned | `-javaagent` in the ENTRYPOINT | None | Agent socket `/var/run/datadog` (hostPath) |
| `frontend` (`store-frontend-api`) | Node.js 24.24.0, Next.js 12.3.7 | Datadog SDK: `dd-trace` 6.23.0 | `NODE_OPTIONS=--require dd-trace/init` (npm scripts) | None | Agent socket |
| `discounts` (`store-discounts`) | Python 3.11.13, Flask | Datadog SDK: `ddtrace` 4.16.1 | `ddtrace-run`, and `ddtrace.patch(logging=True)` in the code | None | Agent socket |
| `backend`, `worker` | Ruby 3.1.7, Rails, Sidekiq | Datadog SDK: `datadog` gem 2.42.0 | `require: 'datadog/auto_instrument'`, initializer | None | Agent socket |
| `service-proxy` | nginx 1.28.0 | `nginx-datadog` module, App & API Protection on | `load_module` | None | Agent socket (`DD_TRACE_AGENT_URL`) |

| Component | Found where | Version | Owner |
|---|---|---|---|
| `DatadogAgent` `datadog` (`default`) | Cluster, `k8s-manifests/datadog/datadog-agent.yaml` | Agent and Cluster Agent 7.85.5, Operator chart 2.33.0 (1.32.0) | This repository, applied by hand |
| OpenTelemetry Collector, OpenTelemetry Operator, `Instrumentation`, cert-manager | Not found | — | — |
| Argo CD, Flux | Not found | — | — |
| `postgres` (`store-db`), `redis` | StatefulSets with PersistentVolumeClaims | 15, 6.2 | This repository |

Pre-existing issues: the `frontend` logs `fetch failed: connect ECONNREFUSED` to the `service-proxy` ClusterIP several
times a minute, while `curl` from the same pod succeeds; and part of the `store-ads` spans report the version `dev`,
the image tag, instead of `DD_VERSION=1.0.0`.

## Audit (Step 2) and what the branch does (Step 3)

| Rule | Component | Status | Change |
|---|---|---|---|
| C-14 | Cluster | to apply | Level 1 for APM only: daemon DDOT Collector, cluster collector and kube-state-metrics off, daemon logs/kubelet/host/cAdvisor collection off (`values.yaml`) |
| C-01, C-02, C-04, C-06 to C-09 | Daemon DDOT Collector | to apply | From the reference values: Datadog exporter (key and site from `datadog-secret`), Datadog connector before `traces/sampling`, no `env` detector, delta conversion, Datadog extension, internal metrics through OTLP, OTLP on 4317 and 4318 |
| C-03 | Collector and workloads | to apply | `k8s_attributes` with `otel_annotations: true`; `resource.opentelemetry.io/service.name`, `service.version`, `deployment.environment.name`, and `datadog.log.source` annotations on the three DDOT workloads. `datadog.host.name` not set: compare the `host` tag after the rollout |
| C-03 middleware identity | `postgres`, `redis` | skipped | Their logs and metrics stay with the Datadog Agent, which already tags them `store-db` and `redis` |
| C-10, A-06 | Collector, Agent | to apply | `clusterName` and `k8s.cluster.name` `storedog-k8s`, as the `DatadogAgent`. The Agent hostname stays `lima-rancher-desktop` (not changed to `<node>-<cluster>`) |
| C-11 | Collector | to apply | `deployment.environment.name: storedog-k8s` with `resourceAttributesAction: insert` |
| C-12 | Middleware | already satisfied | The Agent's `postgres`, `redisdb`, and `nginx` checks stay |
| C-13 | Daemon collector Service | to verify | Set by the OpenTelemetry Operator for a DaemonSet: check `internalTrafficPolicy: Local` after the install |
| O-01 to O-06 | OpenTelemetry Operator | skipped | No injection: the SDKs are in the images. `instrumentation.enabled: false` (S-08) |
| S-01, S-04, S-05, S-08 | `ads`, `frontend`, `discounts` | to apply | DDOT variables in the container env, `admission.datadoghq.com/enabled: "false"` label, downward API resource attributes |
| S-01 Node.js `TracerProvider` | `frontend` | skipped | The application doesn't use the OpenTelemetry API |
| S-01 Python first import | `discounts` | skipped | No OTLP logs (`DD_LOGS_OTEL_ENABLED=false`), no OpenTelemetry metrics in the code |
| S-02 | DDOT workloads | already satisfied | The SDKs keep the Agent socket for the profiles and Remote Configuration; `DD_AGENT_HOST` not set |
| S-03 | `discounts` | to apply | `OTEL_EXPORTER_OTLP_PROTOCOL=http/protobuf` |
| S-06 | DDOT workloads | already satisfied | `DD_PROFILING_*` and `DD_RUNTIME_METRICS_ENABLED` already explicit in the env |
| S-07 | DDOT workloads | to apply | JVM and Node.js runtime metrics over OTLP with OpenTelemetry names; Python stays on DogStatsD |
| S-09 | `ads` | to apply | `dd-java-agent` pinned to 1.69.1 in the Dockerfile; no `-Ddd.*` properties, no `JAVA_TOOL_OPTIONS`; memory limit 512Mi to 768Mi |
| S-10 | DDOT workloads | already satisfied | The Agent tails the JSON logs, which carry `dd.trace_id`; `DD_LOGS_OTEL_ENABLED=false` for Node.js and Python |
| S-11 | DDOT workloads | to apply | Service identity from `DD_SERVICE`, `DD_VERSION`, `DD_ENV`, unchanged. Added afterwards, from S-11's Fix (skill finding F13): `tags.datadoghq.com/*` labels with the same values, read by the `DD_*` variables |
| S-12 | — | skipped | Level 1: the SDKs export to the daemon DDOT Collector, not to the Agent |
| S-13 | DDOT workloads | to apply, with warnings | Operation names change for `discounts` and `frontend`; trace sampling unset, so every trace is kept (open decision); `discounts` upgraded to `ddtrace` 4.17.2 |
| S-13 | `backend`, `worker`, `service-proxy` | skipped | No DDOT SDK for Ruby and `nginx-datadog`: they stay on the Datadog SDK and the Agent socket; default propagation styles keep the traces connected |
| A-01, A-02, A-04 | `DatadogAgent` | already satisfied | No change to the Agent (APM only): it keeps its features, the Cluster Agent, and no Single Step Instrumentation |
| A-03 | `DatadogAgent` | skipped | Live Debugger and Dynamic Instrumentation not enabled (decision) |
| A-05 | `DatadogAgent` | skipped | Optional, not part of the approved defaults |
| Chart version | Kube Stack | to apply | New install at 0.29.0, the version of the guide's `install` script: no workaround except `storeCheckpoints: false` |
| Known gaps | — | skipped | No Go workload; the Agent keeps tailing the logs |

## Checks done

- `helm template` of chart 0.29.0 renders one `OpenTelemetryCollector` (daemon) and no `Instrumentation`. Its
  pipelines declare and use the same components, with no `prometheus/cadvisor` receiver and no `metrics/cadvisor`
  pipeline, and no `volumes: null`.
- `kubectl apply --dry-run=server` accepts the three DDOT Deployments.
- The DDOT images build (`storedog-local/ads-java:dev-ddot` with `dd-java-agent` 1.69.1,
  `storedog-local/discounts:dev-ddot` with `ddtrace` 4.17.2; `frontend:dev-ddot` is `frontend:dev`).
- Not checked: the `OpenTelemetryCollector` against its CRD, which isn't installed yet (Step 4).

## Step 4: rolled out and verified

The rollout and the `verify-otel` results are in [`verify/verify-results.md`](verify/verify-results.md), with the
rollout times in [`rollout-times.env`](rollout-times.env). Captures of the cluster after the rollout are in
`after/cluster/`.
