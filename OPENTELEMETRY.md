# OpenTelemetry in Storedog

The `ads`, `discounts` and `frontend` services run DDOT SDKs, Datadog's version of the OpenTelemetry SDKs. Standard `OTEL_*` environment variables configure them, and they send traces and metrics over OTLP to a DDOT Collector, which exports them to Datadog and computes the APM RED metrics (request rate, error rate and duration). DDOT SDKs and the DDOT Collector are in Preview.

A Datadog Agent runs next to the DDOT Collector. It serves the Continuous Profiler and Remote Configuration of the SDKs, and the services that stay on the Datadog SDK.

## Services instrumented

| Service | Language | SDK and attach method | Config location | Signals |
|---|---|---|---|---|
| `ads` (`store-ads`) | Java | `dd-java-agent` 1.70.0, `-javaagent` in the `ENTRYPOINT` of the image | `docker-compose*.yml`, `k8s-manifests/storedog-app/deployments/ads.yaml` | Traces, metrics, logs written with the OpenTelemetry Logs API. The other logs: standard output |
| `discounts` (`store-discounts`) | Python | `ddtrace[opentelemetry]` 4.18.0, `ddtrace-run` | `docker-compose*.yml`, `k8s-manifests/storedog-app/deployments/discounts.yaml` | Traces, metrics. Logs: standard output |
| `frontend` (`store-frontend-api`) | Node.js | `dd-trace` 6.23.0, `--require dd-trace/init` in `package.json` | `docker-compose*.yml`, `k8s-manifests/storedog-app/deployments/frontend.yaml` | Traces, metrics. Logs: standard output |

## Services not instrumented

| Service | Language | Reason |
|---|---|---|
| `backend`, `worker` | Ruby | No DDOT SDK for Ruby: they keep the Datadog SDK, which sends to the Datadog Agent |
| `service-proxy` | nginx | No DDOT SDK: it keeps the Datadog module for nginx, which sends to the Datadog Agent |
| `ads-python`, `dbm` | Python | Optional services that the default deployments don't start: they keep the Datadog SDK. To move them, follow the `discounts` service |
| `store-frontend` | Browser | Browser telemetry uses Datadog RUM |

## What collects the telemetry

| Telemetry | Docker Compose | Kubernetes |
|---|---|---|
| Traces and metrics of the instrumented services | `ddot-collector` service, configured in `services/ddot-collector/config.yaml` | DDOT Collector DaemonSet, configured in `k8s-manifests/opentelemetry/values.yaml` |
| Container logs | Datadog Agent | DDOT Collector DaemonSet |
| Kubernetes objects and state | Not applicable | DDOT Collector Deployment |
| Host and container metrics | Datadog Agent | DDOT Collector DaemonSet. The core checks of the Datadog Agent also run |
| Checks of PostgreSQL, Redis and nginx, Kubernetes events, profiles | Datadog Agent | Datadog Agent |

## Required variables

- Docker Compose: `DD_API_KEY`, `DD_SITE` (default `datadoghq.com`), `DD_ENV` and `DD_HOSTNAME`, the same ones as before. The `x-otel` section holds the shared `OTEL_*` variables.
- Kubernetes: `K8S_CLUSTER_NAME`, and the `datadog-secret` secret of the `opentelemetry-operator-system` namespace, as [k8s-manifests/README.md](k8s-manifests/README.md) describes.

`DD_SERVICE`, `DD_ENV` and `DD_VERSION` keep the same values as `OTEL_SERVICE_NAME` and `OTEL_RESOURCE_ATTRIBUTES`: change both together. On Kubernetes, the labels and annotations of the pod template set them.

## Settings that keep the APM RED metrics correct

- `DD_TRACE_SAMPLE_RATE=1` and `DD_TRACE_RATE_LIMIT=100000` on `service-proxy`. `service-proxy` starts the traces. Without these settings, the Datadog Agent tells it which share of the traces to keep, the DDOT SDKs don't export the traces that it drops, and the DDOT Collector can't count them. The rate limit matters too: once a sample rate is set, its default value keeps at most 100 traces per second. Keeping every trace increases the ingested volume: to reduce it, sample in the DDOT Collector, after the Datadog connector.
- `DD_TRACE_STATS_COMPUTATION_ENABLED=false` on `discounts`. Without it, `ddtrace` 4.18.0 also sends its own request metrics to the Datadog Agent, under the previous operation names.

## Switch a service to an upstream OpenTelemetry SDK

Replace the SDK in the image: the OpenTelemetry Java agent instead of `dd-java-agent`, `opentelemetry-distro` and `opentelemetry-instrument` instead of `ddtrace` and `ddtrace-run`, or `@opentelemetry/auto-instrumentations-node/register` instead of `dd-trace/init`. Remove the `DD_*` activation variables and `OTEL_TRACES_SPAN_METRICS_ENABLED`. The other `OTEL_*` variables stay the same. Set `OTEL_LOGS_EXPORTER=none`, because the standard output is already collected.

Never load two SDKs in one process.

## Validate

1. Start Storedog and request `/`, `/services/ads/ads` and `/services/discounts/discount` on `service-proxy`.
2. Check the startup line of the SDK: `docker compose logs ads | grep 'DATADOG TRACER CONFIGURATION'` shows `"otlp_traces_export_enabled":true`.
3. In Datadog APM, search for `service:store-ads`, `service:store-discounts` and `service:store-frontend-api`, with your `env`.
