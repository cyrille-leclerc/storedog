# Step 4 rollout and verify-otel results

Rollout done on 2026-12-10, following `k8s-manifests/opentelemetry/README.md`. Rollout times are in
[`../rollout-times.env`](../rollout-times.env). All checks count only data newer than each workload's rollout time and
from the new pods.

## Rollout

| Step | Result |
|---|---|
| cert-manager v1.21.3 | Installed in `cert-manager` |
| `datadog-secret` in `opentelemetry-operator-system` | `api-key` and `dd-site=datadoghq.eu` |
| OpenTelemetry Kube Stack chart 0.29.0 | One `OpenTelemetryCollector` (`daemon`, DaemonSet, `datadog/ddot-collector:7.86.0`), no `Instrumentation`, no `volumes: null` rejection |
| C-13 | The daemon collector Service has `internalTrafficPolicy: Local` |
| OTLP check from `storedog` | `200` |
| `ads` (canary) | 2026-12-10T20:05:56Z, then `discounts` 20:08:42Z, `frontend` 20:08:44Z, images `:dev-ddot` |

Traffic: Puppeteer can't run on this cluster (see below), so a `curl-traffic` Deployment in `fake-traffic` loops over
`/`, `/products`, the backend storefront API, `/services/ads/ads`, an ad banner, and `/services/discounts/discount`.

## verify-otel

| Check | `ads` (Java) | `discounts` (Python) | `frontend` (Node.js) |
|---|---|---|---|
| Step 1: one SDK | Pass: no init container from SSI, `admission.datadoghq.com/enabled=false` | Pass | Pass |
| Step 1: configuration | Pass: startup line shows OTLP traces, metrics, and logs export to the daemon collector, `OTEL_RESOURCE_ATTRIBUTES` with the pod identity, `service.version=1.0.0`, env `storedog-k8s` | Pass: `ddtrace` 4.17.2, `OTEL_EXPORTER_OTLP_PROTOCOL=http/protobuf`, `DD_LOGS_OTEL_ENABLED=false` | Pass: `dd-trace` 6.23.0, OTLP traces and metrics on, OTLP logs off, Agent socket kept |
| Step 2: errors since the rollout | None. No restart, no OOMKilled | None | None. The `ECONNREFUSED` errors of the baseline didn't come back |
| Step 3: collector | No export error in the daemon collector logs | Same | Same |
| Step 4: traces | Pass, from the new pod, version `1.0.0` (the `dev` version of the baseline is gone) | Pass | Pass |
| Step 4: operation names (S-13) | Unchanged: `servlet.request`, `spring.handler`, `postgresql.query` | `flask.request` → `http.server.request`, `postgres.query` → `postgresql.query` | `web.request` and `next.request` → `http.server.request`: `trace.http.server.request.hits` counts each request twice (38 against 20 per bucket during the overlap) |
| Step 4: APM trace metrics | `trace.servlet.request.hits` | `trace.http.server.request.hits`, `trace.postgresql.query.hits` (same ~200 queries per request as before: pre-existing N+1) | `trace.http.server.request.hits` |
| Step 4: logs | Pass: 149 of 200 logs with a `trace_id`, through the Datadog Agent; the logs of a `servlet.request` trace link to it | Pass: 131 of 133 | Pass: 31 of 72 (logs outside requests have none) |
| Step 4: runtime metrics (S-07) | Over OTLP: `jvm.memory.used`, tagged `pod_name` | Through DogStatsD: `runtime.python.mem.rss` | Over OTLP: `v8js.memory.heap.used`, `nodejs.eventloop.delay.p50`, tagged `pod_name` |
| Step 4: profiles (S-13) | Pass: Java profile types from the new pod, through the Agent socket | Pass | Pass |
| Trace connections | `service-proxy` (nginx, Datadog SDK) → `ads` (DDOT) in one trace | — | `frontend` (DDOT) → `service-proxy` → `backend` (Ruby, Datadog SDK) in one trace |
| Step 5: duplicates | None | None | No new duplicate. Each outgoing call has two `http.client.request` spans, `http` and `fetch`: the same pair as before the migration (63 and 63 `http.request` spans with the Datadog SDK), so pre-existing. No OTLP log, so each log line arrives once |
| Memory | 331Mi with the DDOT SDK, against 333Mi before: the 768Mi limit leaves room, but wasn't needed here | 102Mi | 288Mi |

Step 6: the Kubernetes events of the rollout reach Datadog Event Management through the Agent. Fleet Automation lists
`lima-rancher-desktop` with `Datadog OpenTelemetry Collector` and `daemonset`.

Not tested: the raw OTLP semantic-convention attributes (Step 3 needs a temporary `debug` exporter on the collector).

## Findings for the skill and the guide

- `verify-otel` Step 4 groups the OTLP runtime metrics `by {k8s.pod.name}`, which returns `N/A`: Datadog tags them
  `pod_name`. Its hint that "a series without `k8s.pod.name` came through DogStatsD" can't tell the transports apart.
- The DDOT Java agent's startup line shows `agent_url: http://localhost:8126` and no socket, while the profiles do reach
  the Agent through `/var/run/datadog/apm.socket`. `verify-otel` could say that the line doesn't show the socket.
- The memory guidance of `adapt-otel` (+100 to 150 MiB for the DDOT Java agent) applies when the image adds a Java
  agent. When `dd-java-agent` already runs as the Datadog SDK, the memory didn't change.
- Puppeteer, the repository's load generator, is amd64 only and crashes under QEMU on arm64 nodes, writing a core dump
  per crash: about 19 GB in an hour. Its manifest has no `ephemeral-storage` limit. That's a repository issue, but the
  skill's "drive the main flows with the repository's load generator" advice needs a fallback when it can't run.
