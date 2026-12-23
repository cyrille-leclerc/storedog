# Findings

About the `dd-instrument-otel` skill at `83e8bb8` (datadog-labs/agent-skills#295), the `dd-apm` skill at `d3eca44`, and the guide `ADAPT-EXISTING-CONFIG.md`. 

| Pull request | Fixes |
|---|---|
| DataDog/opentelemetry-examples#625 (guide) | F1, F2, F10, F14, F15 |
| datadog-labs/agent-skills#295 (`dd-instrument-otel`) | F1, F2, F4, F5, F6, F7, F8, F12 |
| datadog-labs/agent-skills#300 (`dd-apm`) | F1, F2, F11 |

Two findings were wrong in the first version of this file: F3 and F13. Their text below is corrected.

## High

### F1. Requests are missing from the APM RED metrics when the first service of the trace keeps the Datadog SDK

- **Where:** guide (S-13), `dd-instrument-otel`
- **Evidence:** `service-proxy` keeps the Datadog SDK, and the Datadog Agent gives it a sampling rate, 61.5% here. The DDOT SDKs follow its decision and don't export the traces that it drops, so the Datadog connector can't count them. Counted against real requests: `ads` 168 of 254, `discounts` 172 of 254, `frontend` 842 of 1,270.
- **`DD_TRACE_SAMPLE_RATE=1` alone isn't enough:** it also turns on the default limit of 100 traces per second. In a load test of up to 347 requests per second, 2,041 of 4,735 `ads` requests were counted.
- **What the guide says on `main`:** that a service follows the decision of the service that starts the trace, and that the connector needs every trace. It doesn't connect the two for a partial migration, where the first service keeps the Datadog SDK. DataDog/opentelemetry-examples#622 does, for the upstream OpenTelemetry SDKs.
- **Suggested fix:** in S-13, when the service that starts the traces keeps the Datadog SDK, set `DD_TRACE_SAMPLE_RATE=1` and a high `DD_TRACE_RATE_LIMIT` on it, then sample in the OpenTelemetry Collector after the connector. Warn about the higher ingestion.

### F2. `ddtrace` 4.18.0 also sends its own APM RED metrics to the Datadog Agent

- **Where:** guide (S-01, C-02), `dd-instrument-otel` (Python)
- **Evidence:** with `OTEL_TRACES_SPAN_METRICS_ENABLED=false`, `trace.flask.request.hits` and `trace.postgres.query.hits` still arrive, next to `trace.http.server.request.hits`.
- **Suggested fix:** set `DD_TRACE_STATS_COMPUTATION_ENABLED=false` for Python when a Datadog Agent is reachable. Tested here on both platforms.

## Medium

### F4. The destination of a service that leaves the Datadog SDK is ambiguous

- **Where:** `dd-instrument-otel`
- **Evidence:** the application has a Datadog Agent without an OTLP receiver. The skill says to add no OpenTelemetry Collector on its own, and doesn't say what to do then.
- **Suggested fix:** for this starting point, recommend the DDOT Collector, and ask before adding it.

### F5. The skill has no DDOT Collector version or configuration for Docker Compose

- **Where:** `dd-instrument-otel`, and the guide revision that `dd-apm` pins
- **Evidence:** the configuration came from the guide on `main`. The pinned revision only points to the documentation.
- **Suggested fix:** link to the Docker Compose section of the guide. datadog-labs/agent-skills#262 already updates the revision that `dd-apm` pins.

### F6. `ddtrace-run` isn't covered

- **Where:** `dd-instrument-otel` (Python, `verify.md`)
- **Evidence:** the application already starts with `ddtrace-run`. The list of loaders to check for a single SDK doesn't include it.
- **Suggested fix:** say to keep `ddtrace-run`, and add it to the list.

### F7. A Java agent in the image isn't covered

- **Where:** `dd-instrument-otel` (Java)
- **Evidence:** `-javaagent` is in the `ENTRYPOINT`, and the Dockerfile downloads the latest release.
- **Suggested fix:** say to keep the attach method and to pin the version, as S-09 of the guide does for Kubernetes.

### F8. What to do with languages without a DDOT SDK is ambiguous

- **Where:** `dd-instrument-otel`
- **Evidence:** for Ruby and nginx, one passage says to keep the existing SDK, and another says to use the upstream SDK.
- **Suggested fix:** keep the Datadog SDK of an application that already has one, and use the upstream SDK for a new one.

### F9. The DDOT Collector 7.86.0 loses some infrastructure tags with the reference values

- **Where:** guide, reference `values.yaml`
- **Evidence:** on k3s, the tagger of the `infraattributes` processor doesn't find the kubelet and logs `Impossible to reach Kubelet through HTTPS`. Traces and logs lose `image_id`, `docker_image`, `short_image`, `kube_qos`, `pod_phase` and `kube_ownerref_kind`. The tags that come from `k8s_attributes`, such as `pod_name` and `kube_deployment`, stay.
- **Rolled back:** the first version of this dry run set `DD_KUBERNETES_KUBELET_HOST` on the DaemonSet. It works, but it's a Datadog-specific variable that the OpenTelemetry Operator doesn't set.
- **Suggested fix:** use the DDOT Collector 7.87.0, which reads the pods from the Kubernetes API server by default. On 7.86.0, `use_kubelet_collector: false` in the `dogtel` extension does the same. Both were tried on the test cluster and aren't part of this change.

### F10. Installing the DDOT Collector sends existing logs again

- **Where:** guide (C-14 level 1, S-10)
- **Evidence:** the guide describes this for Docker Compose, not for Kubernetes. The `file_log` receiver starts at the beginning of each file, so it sent again 154 `ads` lines that the Datadog Agent had already collected. It happens once.
- **Suggested fix:** warn about it in the rollout step.

## Low

### F11. `adapt-otel` writes copies of the manifests

- **Where:** `dd-apm`
- **Evidence:** it puts variants in a separate folder. This dry run changed the original files.
- **Suggested fix:** change the files in place by default.

### F12. Shared `OTEL_*` variables need the map form of `environment`

- **Where:** `dd-instrument-otel` (Docker Compose)
- **Evidence:** a YAML merge doesn't work with the list form that Storedog uses, so the diff also converts the existing variables.
- **Suggested fix:** say it, and offer `env_file` as an option that keeps the list.

### F14. Next.js server spans lose their route

- **Where:** DDOT SDK for Node.js, `dd-trace` 6.23.0
- **Evidence:** with OpenTelemetry semantics, the resource of the `next` server spans is `GET` instead of `GET /[...pages]`.
- **Suggested fix:** report it to the SDK team, and list it in the known gaps of the guide.

### F15. Multi-line logs are split on Kubernetes

- **Where:** guide (C-14 level 1)
- **Evidence:** `backend` and `worker` use `auto_multi_line_detection` of the Datadog Agent, which no longer collects their logs. Tested with a pod that prints three Ruby errors with their stack traces: nine log entries in Datadog.
- **Suggested fix:** list it among the changes of level 1, with the `file_log` equivalent.

## Not defects

### F3. Four sections that the skill links to aren't in the guide yet

- **Where:** `dd-instrument-otel/references/deployment.md`
- **Evidence:** the sections C-01 (under its new title), C-15, S-14 and "Choose DDOT or upstream OpenTelemetry for each component" aren't on `main`. They are in DataDog/opentelemetry-examples#622, which is approved. The first version of this file called these links broken.
- **What to do:** merge #622 before datadog-labs/agent-skills#295. The links need no change.

### F13. The permission for the check in Datadog

- **Where:** `dd-instrument-otel` (`verify.md`)
- **Evidence:** the first version of this file said that the permission isn't documented. `verify.md` does name the `apm_read` scope, and explains the 403.
- **What to do:** nothing.
