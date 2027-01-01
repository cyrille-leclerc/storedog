# OpenTelemetry in the Docker Compose setup

The `ads` (Java) and `discounts` (Python) services run a DDOT SDK, Datadog's version of the OpenTelemetry SDK. They send OTLP to a DDOT Collector, which exports to Datadog. The other services keep their Datadog SDK and send to the Datadog Agent (`dd-agent`).

- DDOT SDKs are in Preview. Each service can switch to the upstream OpenTelemetry SDK later.
- The DDOT Collector is generally available on Kubernetes, and not in Docker Compose.

## Files changed

- `docker-compose.yml` and `docker-compose.dev.yml`: the `ddot-collector` service, and the environment of `ads` and `discounts`
- `ddot-collector/config.yaml`: the pipelines of the DDOT Collector
- `services/ads/java/Dockerfile`: `dd-java-agent` pinned to 1.70.0, instead of the latest release
- `services/discounts/requirements.txt`: `ddtrace[opentelemetry]` 4.18.0, instead of `ddtrace` 4.16.1, and the `opentelemetry-*` packages pinned below 1.46
- `services/discounts/discounts.py`: one import that makes `ddtrace` set up its OTLP metrics

## Services instrumented

| Service | Language | SDK and attach method | Config location | Signals |
|---|---|---|---|---|
| `ads` | Java | DDOT SDK, `-javaagent` in the `ENTRYPOINT` of its image | `environment` in both Compose files | Traces, metrics over OTLP; logs through `dd-agent` |
| `discounts` | Python | DDOT SDK, `ddtrace-run` in the Compose `command` | `environment` in both Compose files | Traces, metrics over OTLP; logs through `dd-agent` |

## Services not instrumented

| Service | Language | Reason |
|---|---|---|
| `frontend` | Node.js | Stays on the Datadog SDK, as requested |
| `backend`, `worker` | Ruby | Stay on the Datadog SDK, as requested; Ruby has no DDOT SDK |
| `service-proxy` | nginx | Stays on the Datadog module, as requested; it has no DDOT SDK |
| `services/ads/python`, `services/dbm` | Python | Not in the Compose files; not requested |
| `puppeteer`, `postgres`, `redis` | - | No APM SDK |

The Kubernetes manifests are unchanged: with the new images, their pods stay on the Datadog SDK.

## Before you deploy

1. **Publish the new images first.** `docker-compose.yml` runs published images. An older `discounts` image has `ddtrace` 4.16.1, which is below the minimum for these settings, and no OpenTelemetry packages.
2. **Decide on the sampling of `service-proxy`.** It starts the traces of `ads` and `discounts` with the sampling rate of `dd-agent`, and the DDOT SDKs don't export the traces that it drops. The request counts of the two services are then too low. To fix it, add these variables to `service-proxy`. They raise the volume of ingested spans, so this change was left to you:

   ```yaml
   - DD_TRACE_SAMPLE_RATE=1
   - DD_TRACE_RATE_LIMIT=100000
   ```

3. **Update the monitors, SLOs and dashboards** of the two services:
   - `discounts`: `trace.flask.request.*` becomes `trace.http.server.request.*`, and `postgres.query` becomes `postgresql.query`. The internal Flask spans get the `Internal` operation name.
   - `ads`: the operation names, such as `servlet.request`, stay the same.
   - Both: the HTTP tags follow the OpenTelemetry semantic conventions. The resource of a server span without a route, or of an HTTP client span, is only the method, such as `GET`. Runtime metrics get OpenTelemetry names, such as `jvm.memory.used`.
4. **Record the ingested spans** of the two services (`datadog.estimated_usage.apm.ingested_spans`). The sampling rates of `dd-agent` no longer apply to the traces that these services start, so the volume and its cost can grow. To reduce it, add a sampling processor to the `traces/sampling` pipeline of the DDOT Collector.
5. **Move one service first,** and compare it before and after.

## Logs

`dd-agent` still tails the standard output of both services, with trace and span IDs in each log line, so each line is sent once. `DD_LOGS_OTEL_ENABLED` is `false` for `discounts`, because `true` would send each line a second time. It is `true` for `ads`, where it only covers logs emitted with the OpenTelemetry Logs API, which `ads` doesn't use today.

## Required variables

- `DD_API_KEY`: read by `dd-agent` and `ddot-collector` only. The two services hold no key.
- `DD_SITE`: read by `ddot-collector`, `datadoghq.com` by default. `dd-agent` doesn't get it from the Compose files: when you use another site, set it there too.
- `DD_HOSTNAME`: the same value for `dd-agent` and `ddot-collector`, so that the telemetry has one host.

The Continuous Profiler still sends its profiles to `dd-agent`, through `DD_AGENT_HOST`.

## Validate

```sh
docker compose config -q
docker compose logs ddot-collector | grep -i error
docker compose logs ads discounts | grep 'DATADOG TRACER CONFIGURATION'
```

Then open `https://app.datadoghq.com/apm/traces?query=service:store-ads`, and the same page for `store-discounts`.

## Switch SDK

- **Back to the Datadog SDK:** remove the OpenTelemetry and DDOT SDK variables of the service, from `OTEL_SERVICE_NAME` on. The image doesn't change.
- **To the upstream SDK:** replace `dd-java-agent` with the upstream OpenTelemetry Java agent, or `ddtrace` with `opentelemetry-distro`, its OTLP exporter and its instrumentation packages. Keep the `OTEL_*` variables, and remove the `DD_*` variables that activate the DDOT SDK. Turn off the host detectors of the upstream SDK, and choose one path for the logs, because the upstream SDKs export them too.

## Workarounds to remove later

- The `opentelemetry-*` pins in `requirements.txt`: once the `ddtrace` release includes [dd-trace-py#22498](https://github.com/DataDog/dd-trace-py/pull/22498)
- `DD_TRACE_STATS_COMPUTATION_ENABLED=false` and `import opentelemetry.metrics`: check them at each `ddtrace` update

A Single Step Instrumentation installation on the Docker host would add a second SDK. If `docker system info --format '{{.DefaultRuntime}}'` prints `dd-shim`, set `DD_INSTRUMENT_SERVICE_WITH_APM=false` on both services.
