# OpenTelemetry Collector for the DDOT SDKs

The `ads`, `discounts`, and `frontend` services run DDOT SDKs, Datadog's version of the OpenTelemetry SDKs. They export
their traces, metrics, and logs over OTLP to the DDOT Collector, Datadog's version of the OpenTelemetry Collector,
deployed as a DaemonSet with the OpenTelemetry Kube Stack Helm chart. The DDOT Collector decoupled from the Datadog
Agent is in Public Preview.

The `backend`, `worker` (Ruby), and `service-proxy` (`nginx-datadog`) services have no DDOT SDK: they keep the Datadog
SDK and send to the Datadog Agent.

The Datadog Agent of `../datadog/datadog-agent.yaml` stays:

- for the Datadog-specific capabilities of the DDOT SDKs, such as the Continuous Profiler: it proxies Remote
  Configuration and transports the add-ons' data, such as the profiles. It collects no core OpenTelemetry telemetry from
  the DDOT SDKs;
- for the pod logs and the Kubernetes and host metrics, during the migration ("Level 1 for APM only" in the guide
  below). The DDOT Collector only receives the OTLP telemetry of the DDOT SDKs.

The configuration follows [Datadog's OpenTelemetry Kube Stack guide][guide] (`ADAPT-EXISTING-CONFIG.md`):

| File | Content |
|---|---|
| `values.yaml` | The guide's reference values, without the cAdvisor metrics and the default `deployment.environment.name` |
| `values-storedog.yaml` | Storedog's cluster name, and the collection that stays in the Datadog Agent during the migration |

## Install

Run after the Datadog Agent (see `../README.md`), with `DD_API_KEY` and `DD_SITE` exported.

1. Create the Datadog API key Secret in the namespace of the OpenTelemetry Collectors:

   ```sh
   kubectl create namespace opentelemetry-operator-system
   kubectl create secret generic datadog-secret --namespace opentelemetry-operator-system \
     --from-literal="api-key=$DD_API_KEY" --from-literal="dd-site=$DD_SITE"
   ```

2. Install cert-manager, for the admission webhook of the OpenTelemetry Operator, unless it's already installed:

   ```sh
   helm upgrade --install cert-manager cert-manager --repo https://charts.jetstack.io \
     --namespace cert-manager --create-namespace --set crds.enabled=true --wait --timeout 5m
   ```

3. Install the OpenTelemetry Operator and the DDOT Collector:

   ```sh
   helm upgrade --install opentelemetry-kube-stack opentelemetry-kube-stack \
     --repo https://open-telemetry.github.io/opentelemetry-helm-charts --version 0.27.3 \
     --namespace opentelemetry-operator-system \
     --values k8s-manifests/opentelemetry/values.yaml \
     --values k8s-manifests/opentelemetry/values-storedog.yaml
   ```

4. Wait for the DDOT Collector, then deploy or restart the Storedog services:

   ```sh
   kubectl rollout status daemonset/opentelemetry-kube-stack-daemon-collector \
     --namespace opentelemetry-operator-system --timeout=5m
   ```

[guide]: https://github.com/DataDog/opentelemetry-examples/tree/main/guides/kubernetes/configuration/opentelemetry-kube-stack/ddot
