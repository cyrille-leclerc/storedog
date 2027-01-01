### Configure the DDOT Collector service

- **Hostname:** the DDOT Collector ignores the `hostname` setting of the `datadog` exporter, and logs
  `hostname "<value>" is ignored in the embedded collector`. It reads the hostname from the `DD_HOSTNAME` environment
  variable instead. When a Datadog Agent runs next to it, set `DD_HOSTNAME` to the hostname of the Datadog Agent, so
  that the traces and the metrics that the DDOT Collector exports have the same host as the host and container
  metrics of the Datadog Agent. In containers, the DDOT SDKs don't set `host.name` in their OTLP resource
  attributes, so the DDOT Collector's hostname applies. Observed with `datadog/ddot-collector:7.86.0`,
  `dd-java-agent` 1.69.1, `ddtrace` 4.17.2, and `dd-trace` 6.23.0, in Docker Compose (2026-12-14). With the
  upstream OpenTelemetry Collector Contrib, set `hostname` in the `datadog` exporter instead.

  Source: the DDOT Collector's `datadog` exporter logs this warning by design, and gets the hostname from the
  Datadog Agent's configuration ([`addEmbeddedCollectorConfigWarnings` in `factory.go`][ddot-exporter-hostname],
  Datadog Agent 7.87.0). No issue tracks a change. When you update the DDOT Collector version, check that function:
  if the warning is gone, the exporter's `hostname` setting may apply, and this item can then recommend it.
- **Converter:** set `DD_OTELCOLLECTOR_CONVERTER_FEATURES=pprof,zpages`. At startup, the DDOT Collector's converter
  adds components to the configuration, and the variable selects them. Its default, in Datadog Agent 7.87.0, enables
  all of them ([`all_settings.go`][ddot-converter-defaults], [converter README][ddot-converter]):
  - a `prometheus` receiver that scrapes the internal metrics on `0.0.0.0:8888`, in its own pipeline to each
    `datadog` exporter. With the OTLP export of the internal metrics of
    [C-08](#c-08-export-the-opentelemetry-collectors-internal-metrics-through-its-own-pipeline), and no `pull`
    reader, nothing listens on port 8888, and the receiver logs `Failed to scrape Prometheus endpoint` every 60
    seconds. With a `pull` reader too, the internal metrics would reach Datadog twice;
  - a `cumulative_to_delta` processor in each metrics pipeline that exports to a `datadog` exporter. When that pipeline
    also has another exporter, such as `debug`, the processor converts its metrics too, and the DDOT Collector logs a
    warning. To also send cumulative metrics to another backend, use separate pipelines, as
    [C-06](#c-06-convert-cumulative-metrics-to-delta) describes (OTEL-3514);
  - an `infraattributes` processor in each pipeline that exports to a `datadog` exporter. It adds the Datadog container
    tags from the DDOT Collector's tagger. It isn't tested outside Kubernetes in this repository, so this value leaves
    it out;
  - the `pprof`, `zpages`, `health_check`, and `ddflare` extensions, and the `opamp` extension in standalone mode, when
    the configuration doesn't declare them.

  The converter also adds the `dogtel` extension in standalone mode, whatever the variable: the
  `datadog/ddot-collector` image runs in standalone mode, with `DD_OTEL_STANDALONE=true`. Verified with
  `datadog/ddot-collector:7.86.0` and Docker Compose (2026-12-14): with `pprof,zpages`, the converter adds the
  `pprof`, `zpages`, and `dogtel` extensions, and nothing else.

  The converter then doesn't add `cumulative_to_delta`: declare it in each metrics pipeline that exports to a
  `datadog` exporter ([C-06](#c-06-convert-cumulative-metrics-to-delta)), as the example below does. The DDOT SDKs
  export delta metrics ([S-04](#s-04-export-delta-metrics)), but the upstream OpenTelemetry SDKs without the delta
  preference, and receivers such as `docker_stats` and `host_metrics`, send cumulative metrics. Found with the AWS
  retail store sample application in Docker Compose (2026-12-16).

  Leaving out `prometheus` is a workaround ([instructions for coding agents](#instructions-for-coding-agents), step
  7): OTEL-3513 tracks adding the scrape only when the DDOT Collector serves its internal metrics in the Prometheus
  format. Once it's fixed, check the converter of the new version, and update this item: the value may then keep the
  default features.

For example, a Docker Compose service, next to the existing `dd-agent` service, with its configuration in
`ddot-collector/config.yaml`:

```yaml
services:
  ddot-collector:
    image: datadog/ddot-collector:7.87.0 # opentelemetry-operator.manager.collectorImage in values.yaml
    command: ["--config=/etc/otelcol/config.yaml"]
    restart: always
    labels:
      # Its own logs have the text format of the Datadog Agent (C-17)
      resource.opentelemetry.io/datadog.log.source: agent
    environment:
      DD_API_KEY: ${DD_API_KEY}
      DD_SITE: ${DD_SITE:-datadoghq.com}
      DD_ENV: ${DD_ENV:-production}
      # The DDOT Collector ignores the hostname setting of the datadog exporter: same host as the Datadog Agent
      DD_HOSTNAME: ${DD_HOSTNAME}
      DD_OTELCOLLECTOR_CONVERTER_FEATURES: pprof,zpages
    volumes:
      - ./ddot-collector/config.yaml:/etc/otelcol/config.yaml:ro
```

```yaml
receivers:
  otlp:
    protocols:
      grpc:
        endpoint: 0.0.0.0:4317
      http:
        endpoint: 0.0.0.0:4318
processors:
  # Only for the telemetry that has no deployment.environment.name: insert keeps the SDK's value (C-11)
  resource/global:
    attributes:
      - action: insert
        key: deployment.environment.name
        value: ${env:DD_ENV}
  # The converter doesn't add it with DD_OTELCOLLECTOR_CONVERTER_FEATURES=pprof,zpages (C-06)
  cumulative_to_delta: {}
connectors:
  datadog/connector:
    traces:
      compute_stats_by_span_kind: true
      compute_top_level_by_span_kind: true
      peer_tags_aggregation: true
exporters:
  datadog/exporter:
    api:
      key: ${env:DD_API_KEY}
      site: ${env:DD_SITE}
extensions:
  datadog:
    api:
      key: ${env:DD_API_KEY}
      site: ${env:DD_SITE}
  health_check:
    endpoint: 0.0.0.0:13133
service:
  extensions: [health_check, datadog]
  pipelines:
    traces:
      receivers: [otlp]
      processors: [resource/global]
      exporters: [datadog/connector]
    traces/sampling:
      receivers: [datadog/connector]
      exporters: [datadog/exporter]
    metrics/span_metrics:
      receivers: [datadog/connector]
      exporters: [datadog/exporter]
    metrics:
      receivers: [otlp]
      processors: [resource/global, cumulative_to_delta]
      exporters: [datadog/exporter]
    logs:
      receivers: [otlp]
      processors: [resource/global]
      exporters: [datadog/exporter]
  telemetry:
    metrics:
      readers:
        - periodic:
            exporter:
              otlp:
                endpoint: http://localhost:4318
                protocol: http/protobuf
```

This configuration is adapted from the `daemon` OpenTelemetry Collector of `collectors.daemon.config` in
[`values.yaml`][values], without its Kubernetes components, and was tested with Storedog in Docker Compose
(2026-12-14), and with `cumulative_to_delta` with the AWS retail store sample application (2026-12-16).

