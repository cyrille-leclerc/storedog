# Verification results

Checked on 2026-12-23 in Datadog (datadoghq.eu), with `env:storedog-skill-compose` and `env:storedog-skill-k8s`. Times are UTC.

| Check | Docker Compose | Kubernetes |
|---|---|---|
| One SDK in each process, with the OTLP export on (`sdk-startup/`) | Passed | Passed |
| The routes of the application answer as before | Passed | Passed |
| No restart after the rollout, no new application error | Passed | Passed |
| `service`, `env` and `version` unchanged | Passed | Passed |
| Traces connected across the Datadog SDK and DDOT SDK services | Passed | Passed |
| APM RED metrics equal to the real requests | Passed, normal traffic | Passed, normal traffic and load test |
| Each log line once, linked to its trace | Passed | Passed, except 154 `ads` lines sent again when the DDOT Collector was installed |
| Multi-line logs in one entry | Not checked | **Failed:** three Ruby errors with stack traces gave nine entries (finding F15) |
| Runtime metrics | Passed, new names | Passed, new names |
| Profiles | Passed for `ads`, `discounts` and `backend` | Passed for `ads`, `discounts` and `backend` |
| Host and container metrics | Passed | Passed |
| Kubernetes state metrics and events | Not applicable | Passed. The events come from the Datadog Agent |
| Redis check | Passed | Passed |
| PostgreSQL check | The check runs. `postgresql.connections` has no data | The check runs. `postgresql.connections` has no data, before or after |
| DDOT Collector in Fleet Automation | Not confirmed: the list shows the Datadog Agent of this host, which has the same hostname | Passed for the DaemonSet |
| No secret value in the change or in this folder | Passed | Passed |

## Requests: reported against real

The real requests are the lines of the `service-proxy` access log.

| Environment and window | Service | Reported | Real |
|---|---|---|---|
| Kubernetes, 09:54:00 to 09:56:00 | `ads` | 89 | 89 |
| | `discounts` | 89 | 89 |
| | `backend` | 382 | 382 |
| | `frontend` | 960 | 470, counted twice (see below) |
| Kubernetes, load test with the default rate limit, 10:00:40 to 10:01:30 | `ads` | 2,041 | 4,735 |
| Kubernetes, same load with `DD_TRACE_RATE_LIMIT=100000`, 10:03:00 to 10:03:50 | `ads` | 7,631 | 7,624 |
| Docker Compose, final configuration, 10:04:00 to 10:05:30 | `ads` | 77 | 77 |
| | `discounts` | 77 | 77 |
| | `backend` | 289 | 305, queried 39 seconds after the window |
| | `frontend` | 760 | 380, counted twice |

`frontend` counts each request twice because `web.request` and `next.request` both become `http.server.request`. The guide documents it. The small differences come from the edges of the windows.

Datadog needs one to two minutes to receive all the metrics: a first query of the 09:54 window returned 81 for `ads`.

## Details

- **Traces:** all 40 sampled `ads` spans have a parent. The searches also return `ads` error spans on their own, because Datadog indexes them without the rest of the trace. The baseline shows the same.
- **`discounts` logs `Failed to export metrics batch` four times** (09:49:47, 09:52:27, 09:52:47, 09:53:37), 14 to 21 seconds after each restart of the DDOT Collector that this dry run triggered. None since.
- **`frontend` logs six page errors** (`permalink` of undefined, HTML instead of JSON) at the start of the new pod. The baseline has five error lines.
- **Upload error:** the DDOT Collector of Docker Compose had one temporary error at 09:43:17 when it sent its own telemetry.
- **Kubernetes events:** the last query for the `storedog` namespace was empty because nothing happened there after 09:50:30. Earlier events arrived.

## Second check with the DDOT Collector 7.87.0

On Kubernetes, the same day, with only the image tag of the DDOT Collectors changed to 7.87.0. The manifests and the
Compose files of this branch now use 7.87.0 too.

| Check | Result |
|---|---|
| APM RED metrics of `ads`, load test of up to 510 requests per second, 14:35:50 to 14:36:40 | 13,894 counted, 13,894 in the access log of `service-proxy` |
| Multi-line logs in one entry | **Failed**, as with 7.86.0: three errors gave nine entries (finding F15) |
| Infrastructure tags lost with 7.86.0 (finding F9) | Present on the traces and logs of `discounts` |
| `Impossible to reach Kubelet` warning | None |

On Docker Compose, the `ddot-collector` service of this branch was restarted with 7.87.0 at 16:20 UTC. It started without
errors, and a test metric and 11 test traces sent to it over OTLP arrived in Datadog. The 10 traces with HTTP attributes gave
10 hits in `trace.http.server.request.hits`. The Storedog services weren't running, so they weren't checked again.

## Log source of the Datadog Agent and Datadog Operator logs

Added after the dry run, on 2026-12-23. The manifests now set `resource.opentelemetry.io/datadog.log.source: agent`
on these pods, instead of parsing their JSON logs in the DDOT Collector (DataDog/opentelemetry-examples#627). Test
pods wrote one line of each format, in a namespace that the operators ignore:

| Log line | Status without a source | Status with `agent` |
|---|---|---|
| Datadog Agent, JSON, `ERROR` and `CRITICAL` | info | error, critical |
| JMXFetch, wrapped in `msg`, `WARN` | info | warn |
| `system-probe-lite`, text, `WARN` | info | warn |
| Agent Data Plane, JSON, `WARN` | info | warn |
| Datadog Operator, JSON, `ERROR` | info | error |

Then deployed to the cluster at 15:10 UTC, with the DDOT Collector 7.87.0. `after/cluster/` is the capture from before
this change, and still shows the operators. In Datadog, the lines of the new Datadog Agent, Datadog Cluster Agent and
Datadog Operator pods have the source `agent` and the status of their level: 37 `WARN` lines as warn, and 2 `ERROR`
lines as error. The application logs still arrive with their own source.

The DDOT Collector pods got the source `agent` too, at 15:17 UTC. The DDOT Collector writes the text format of the
Datadog Agent, with or without `encoding: json`. The 20 `WARN` lines of the two new pods arrived as warn. A test pod
that wrote an `ERROR` line in this format got the status error. The `klog` lines of the Kubernetes client library stay
info.
