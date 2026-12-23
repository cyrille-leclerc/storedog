# Debug data of the DDOT migration dry run

> [!NOTE]
> **Debug data, not part of the change.** This folder records a dry run of the `dd-instrument-otel` agent skill on
> Storedog. Nothing in the application reads this folder. To review the change, read the other files of the pull request.

Start with [`skill-findings.md`](skill-findings.md) for what the dry run says about the skill, and
[`verify/verify-results.md`](verify/verify-results.md) for the checks.

## Setup

| Item | Value |
|---|---|
| Date | 2026-12-23. All times are UTC |
| Skill | `dd-instrument-otel` at `83e8bb8` (datadog-labs/agent-skills#295), which hands Kubernetes over to `dd-apm` (`k8s-otel/adapt-otel`, `verify-otel`, `onboarding-summary-otel`) at `d3eca44` |
| Guide | `ADAPT-EXISTING-CONFIG.md` of DataDog/opentelemetry-examples at `e128a162`, the revision that `dd-apm` pins. The Docker Compose section comes from `main` at `b0256b2` |
| Docker Compose | Rancher Desktop, Docker 29.9.2, arm64. Datadog Agent 7.87.0, standalone DDOT Collector 7.86.0, then 7.87.0 |
| Kubernetes | Rancher Desktop, k3s v1.37.3, one arm64 node. Datadog Agent 7.85.5 (Operator chart 2.33.0), DDOT Collector 7.86.0, then 7.87.0 (OpenTelemetry Kube Stack chart 0.29.0), cert-manager v1.21.3 |
| DDOT Collector version | The change uses 7.87.0. The dry run used 7.86.0: `before/`, `after/cluster/`, `after/compose/` and the first checks are from that version. [`verify/verify-results.md`](verify/verify-results.md) lists what was checked again with 7.87.0 |
| SDKs before | `dd-java-agent` 1.70.0 (the latest release, not pinned), `ddtrace` 4.16.1, `dd-trace` 6.23.0 |
| SDKs after | `dd-java-agent` 1.70.0 (pinned), `ddtrace` 4.18.0 with `opentelemetry-*` 1.45.3, `dd-trace` 6.23.0 |
| Datadog site | datadoghq.eu |
| Traffic | A `curl` loop on eight routes of `service-proxy`, including two error routes. Two load tests of 20 seconds on `/services/ads/ads` |

## Folder map

| Path | Content |
|---|---|
| `before/`, `after/` | `cluster/`: workloads, Datadog Agent, Helm values, pods, Secret names. `compose/`: containers, packages, Datadog Agent status. `datadog/`: spans, APM RED metrics, logs and runtime metrics, as queried in Datadog. `repo-rendered/`: the Compose files and manifests, rendered with placeholder values |
| `before/cluster/runtime-state.md` | Summary of the state before the migration |
| `diff/` | `source.diff`: the change. `repo-vs-cluster.txt`: the rendered manifests against the captured workloads. `collector-values-vs-reference.diff`: the Helm values against Datadog's reference. The other files compare before and after |
| `env/`, `sdk-startup/` | The environment of each container, and the configuration that each SDK logs when it starts, for both platforms |
| `reference/` | Datadog's reference values at the guide revision |
| `verify/` | The checks and their results, and the onboarding summary |
| `skill-findings.md` | The findings about the skills and the guide |
| `env.sh`, `rollout-times.env` | The rendering variables, and the time of each rollout |

Values of variables whose name contains `KEY`, `TOKEN`, `PASSWORD` or `SECRET` are redacted. The raw spans aren't included.

## Local deviations

Applied to the local environments only, not in the change:

- **Images:** built locally (`storedog-dryrun/*`), because the published images of this release are amd64 only.
- **Datadog site:** datadoghq.eu instead of datadoghq.com.
- **Other containers of this Docker host:** excluded from the Datadog Agents. The first filters on the cluster didn't work: from about 09:33:30 to 09:39:08, the Datadog Agent of the cluster also reported the container metrics of unrelated local containers.
- **Ports:** the ports of `service-proxy` aren't published on Docker Compose, and `hostNetwork` is off on Kubernetes, because port 443 is in use.
- **`frontend` Service:** `publishNotReadyAddresses: true` on Kubernetes. See the known issues in [`before/cluster/runtime-state.md`](before/cluster/runtime-state.md).
- **Puppeteer:** replaced by the `curl` loop, because its amd64 Chrome crashes on arm64.
- **Cluster setup:** `k8s-manifests/cluster-setup/` isn't applied. The cluster has its own storage class.
