# Storedog with DDOT (Datadog OpenTelemetry)

This folder deploys Storedog's APM with the DDOT SDKs and a DDOT Collector, instead of the Datadog SDKs sending to the
Datadog Agent. It follows Datadog's guide for coding agents at a pinned revision:
[ADAPT-EXISTING-CONFIG.md](https://github.com/DataDog/opentelemetry-examples/blob/5c0005723a85606063b4a06e6a689883abe006d7/guides/kubernetes/configuration/opentelemetry-kube-stack/ddot/ADAPT-EXISTING-CONFIG.md).
The rule IDs in the comments, such as `S-08`, refer to that guide.

The manifests of `ads`, `frontend`, and `discounts` in [`../storedog-app/deployments`](../storedog-app/deployments)
use the DDOT SDKs: install the DDOT Collector of this folder before them.

## What changes

| Workload | Before | With DDOT |
|---|---|---|
| `ads` (Java) | `dd-java-agent`, traces to the Datadog Agent socket | Same agent as the DDOT SDK: traces and metrics over OTLP to the daemon DDOT Collector |
| `frontend` (Node.js) | `dd-trace`, traces to the Datadog Agent socket | Same SDK as the DDOT SDK: OTLP to the daemon DDOT Collector |
| `discounts` (Python) | `ddtrace`, traces to the Datadog Agent socket | Same SDK as the DDOT SDK: OTLP (HTTP/protobuf) to the daemon DDOT Collector |
| `backend`, `worker` (Ruby), `service-proxy` (nginx) | Datadog SDK and `nginx-datadog` | Unchanged: Ruby and the nginx module have no DDOT SDK (S-13). They keep the Datadog Agent socket |
| Datadog Agent | Logs, Kubernetes and host metrics, middleware checks, APM | Unchanged. It keeps the logs, the metrics, and the checks, and receives the profiles and the APM of the Ruby and nginx workloads |

The OpenTelemetry Collector runs as a DaemonSet ("level 1 for APM only" of C-14): it only receives the OTLP telemetry of
the DDOT SDKs. Moving the logs or the infrastructure metrics to it is a later, separate step (A-01).

| File | Content |
|---|---|
| [`values.yaml`](values.yaml) | Values of the OpenTelemetry Kube Stack Helm chart 0.29.0: the OpenTelemetry Operator and the daemon DDOT Collector 7.86.0. Adapted from Datadog's reference values, changes marked `Storedog:` |
| [`../storedog-app/deployments/`](../storedog-app/deployments) | `ads.yaml`, `frontend.yaml`, and `discounts.yaml` configure the DDOT SDKs. Their comments, marked with the guide's rule IDs, explain each setting |

## What to check after the switch

- **Operation names (S-13):** `ads` keeps its operation names, such as `servlet.request`. In `discounts`, `flask.request`
  becomes `http.server.request`, and the other Flask spans get the `Internal` operation name. In `frontend`, the
  `web.request` and `next.request` server spans both become `http.server.request`, so `trace.http.server.request.hits`
  counts each request twice: filter it on the resource names of one of the two spans. Update the monitors and the
  dashboards that use the old names.
- **Trace sampling (S-13):** no Storedog service sets a sample rate. The Datadog Agent's sampling rates don't apply to
  the DDOT SDKs, which then keep every trace. Puppeteer sends a constant load: set `DD_TRACE_SAMPLE_RATE` on the
  workloads, or add a sampling processor to the `traces/sampling` pipeline of `values.yaml`, if the ingested volume must
  stay limited.
- **Runtime metrics (S-07):** the JVM and Node.js runtime metrics take their OpenTelemetry names, such as
  `jvm.memory.used`. The Python runtime metrics keep going through DogStatsD.
- **Image tags (C-03):** `service.version` comes from the `resource.opentelemetry.io/service.version` annotation, set to
  the same `DD_VERSION_*` value as `DD_VERSION`, not from the image tag.

## Prerequisites

- The Datadog Operator and the `DatadogAgent` of [`../README.md`](../README.md).
- Images built from this repository: `services/ads/java/Dockerfile` pins `dd-java-agent` 1.69.1 (S-09), and
  `services/discounts/requirements.txt` pins `ddtrace` 4.17.2.
- The environment variables of [`../README.md`](../README.md), and `DD_API_KEY` and `DD_SITE`.

## Install the OpenTelemetry Operator and the DDOT Collector

```bash
# cert-manager, for the admission webhook of the OpenTelemetry Operator
helm install cert-manager cert-manager --repo https://charts.jetstack.io --version v1.21.3 \
  --namespace cert-manager --create-namespace --set crds.enabled=true --wait --timeout 5m

# The Datadog API key and site of the DDOT Collector (C-01)
kubectl create namespace opentelemetry-operator-system
kubectl create secret generic datadog-secret --namespace opentelemetry-operator-system \
  --from-file=api-key=<(printf '%s' "$DD_API_KEY") --from-literal=dd-site="$DD_SITE"

helm upgrade opentelemetry-kube-stack opentelemetry-kube-stack \
  --repo https://open-telemetry.github.io/opentelemetry-helm-charts --version 0.29.0 \
  --install --namespace opentelemetry-operator-system \
  -f k8s-manifests/opentelemetry/values.yaml --wait --timeout 5m

# helm --wait returns before the OpenTelemetry Operator reconciles the collector
kubectl rollout status daemonset/opentelemetry-kube-stack-daemon-collector -n opentelemetry-operator-system --timeout=5m
# Node-local Service (C-13): expect Local
kubectl get service opentelemetry-kube-stack-daemon-collector -n opentelemetry-operator-system \
  -o jsonpath='{.spec.internalTrafficPolicy}{"\n"}'
```

## Check the OTLP endpoint, then deploy the workloads

Any HTTP status code proves that the endpoint answers from the `storedog` namespace. `000` means it doesn't: don't
deploy the workloads.

```bash
kubectl run otlp-check --rm -i --restart=Never --namespace storedog --image=curlimages/curl -- \
  curl -s -o /dev/null -w '%{http_code}\n' -X POST -H 'Content-Type: application/json' -d '{}' \
  http://opentelemetry-kube-stack-daemon-collector.opentelemetry-operator-system.svc.cluster.local:4318/v1/traces
```

On a cluster that already runs Storedog with the Datadog SDKs, switch one workload at a time, starting with `ads`, and
check its traces in Datadog before the next one:

```bash
envsubst < k8s-manifests/storedog-app/deployments/ads.yaml | kubectl apply -n storedog -f -
date -u +%Y-%m-%dT%H:%M:%SZ   # ROLLOUT_TIME of the workload: the old pod keeps sending until it terminates
```

## Roll back

Apply the manifest of the workload from before this change, with the previous image tag:

```bash
git show <commit before this change>:k8s-manifests/storedog-app/deployments/ads.yaml | envsubst | kubectl apply -n storedog -f -
```

Then, once no workload uses it, remove the DDOT Collector and the OpenTelemetry Operator:

```bash
helm uninstall opentelemetry-kube-stack -n opentelemetry-operator-system
```
