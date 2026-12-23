# DDOT onboarding on `storedog-k8s`

Report of the `onboarding-summary-otel` skill, for the Kubernetes part. DDOT SDKs and the DDOT Collector are in Preview.

## Rules

Guide revision `e128a162`. "Reference" means that the rule comes from Datadog's reference values, used unchanged and not checked one by one.

| Rule | Component | Status | Detail |
|---|---|---|---|
| C-01, C-02 | DDOT Collector | applied | Datadog exporter, and the Datadog connector before the sampling pipeline |
| C-03, C-04, C-06, C-08, C-09, C-13 | DDOT Collector | applied | Reference |
| C-07 | DDOT Collector | applied | The DaemonSet is in Fleet Automation |
| C-10, C-11, A-06 | DDOT Collector, Datadog Agent | applied | `K8S_CLUSTER_NAME` and `DD_ENV` |
| C-12 | Middleware | skipped | The Datadog Agent keeps the PostgreSQL, Redis and nginx checks |
| C-14 | DDOT Collector | applied | Level 1: DaemonSet and Deployment of the OpenTelemetry Kube Stack |
| O-01 to O-06 | OpenTelemetry Operator | skipped | The SDKs are in the images: no injection |
| S-01, S-03, S-04, S-05, S-07, S-08, S-11 | Applications | applied | Environment variables, labels and annotations |
| S-02, S-06 | Applications | already satisfied | Profiler, through the Datadog Agent |
| S-09 | `ads` | applied | Agent of the image kept, version pinned |
| S-10 | Applications | applied | Standard output collected by the DDOT Collector, `DD_LOGS_OTEL_ENABLED` off except in Java |
| S-12 | Applications | skipped | The applications send to the DDOT Collector |
| S-13 | Applications | applied | `ads`, `discounts`, `frontend`. Findings F1 and F2 |
| A-01 | Datadog Agent | applied | Logs, kube-state-metrics and orchestrator explorer off. Events kept (OTEL-3509). The core checks still overlap the metrics of the DDOT Collector: `blocked` in the guide |
| A-02 | Datadog Agent | already satisfied | Cluster Agent kept |
| A-03 | Datadog Agent | skipped | Live Debugger isn't used |
| A-04 | Datadog Agent | applied | `admission.datadoghq.com/enabled: "false"` on the three services |
| A-05 | Datadog Agent | applied | JSON logs |

## Applications

| Application | Starting point | Activation | Traces | Metrics | Logs | Runtime metrics | Duplicates | Outcome |
|---|---|---|---|---|---|---|---|---|
| `store-ads` | Datadog SDK | `-javaagent` in the image | OK | OK | OK, correlated | OTLP | none | passed |
| `store-discounts` | Datadog SDK | `ddtrace-run` in the image | OK | OK | OK, correlated | OTLP | none, with `DD_TRACE_STATS_COMPUTATION_ENABLED=false` | passed |
| `store-frontend-api` | Datadog SDK | `--require dd-trace/init` | OK | OK | OK, correlated | OTLP | requests counted twice, documented | passed |

## Issues that existed before

See [`../before/cluster/runtime-state.md`](../before/cluster/runtime-state.md).

## Left to do

- **Values to fill:** `spec.global.site` of `datadog-agent.yaml`, for a site other than datadoghq.com.
- **Sampling:** every trace is ingested. To reduce the volume, add a sampler to the `traces/sampling` pipeline.
- **Workaround to remove:** the `opentelemetry-*` pins below 1.46 in `services/discounts/requirements.txt` (DataDog/dd-trace-py#22793).
