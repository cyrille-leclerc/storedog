# OpenTelemetry for Storedog on Kubernetes

Storedog sends its traces, metrics, and logs to Datadog with upstream OpenTelemetry components only, without a
Datadog Agent:

- the [OpenTelemetry Operator](https://opentelemetry.io/docs/platforms/kubernetes/operator/), which injects the
  upstream OpenTelemetry SDKs into `ads` (Java), `discounts` (Python), and `frontend` (Node.js);
- the upstream OpenTelemetry SDK for Ruby in the `backend` and `worker` images, and the nginx OpenTelemetry module in
  the `service-proxy` image: the OpenTelemetry Operator doesn't inject them;
- the upstream OpenTelemetry Collector Contrib: a `daemon` OpenTelemetry Collector on each node, which receives the
  OTLP of the workloads, tails the pod logs, and collects the node, pod, and middleware metrics, and a `cluster`
  OpenTelemetry Collector for the cluster-level metrics. They export to Datadog's OTLP intake with the `otlp_http`
  exporter, and compute the APM RED metrics with the `span_metrics` connector.

The configuration follows
[ADAPT-EXISTING-CONFIG.md](https://github.com/DataDog/opentelemetry-examples/blob/main/guides/kubernetes/configuration/opentelemetry-kube-stack/ddot/ADAPT-EXISTING-CONFIG.md)
of DataDog/opentelemetry-examples, with upstream OpenTelemetry for every component. The comments in the manifests cite
its rule IDs, such as `C-12` or `S-15`.

## Files

- `values.yaml`: overlay values of the OpenTelemetry Kube Stack Helm chart, on top of the reference values
  `upstream/values.yaml` of DataDog/opentelemetry-examples. It sets the cluster name and the deployment environment,
  and collects the metrics of PostgreSQL, Redis, and nginx from the `daemon` OpenTelemetry Collector (C-12), in place
  of the Datadog Agent checks.

## Install

Run these commands before deploying Storedog, from the root of this repository, with `DD_API_KEY`, `DD_SITE`, and
`DD_ENV` set in your shell. They follow "Install without the `install` script" of
[INSTALL.md](https://github.com/DataDog/opentelemetry-examples/blob/main/guides/kubernetes/configuration/opentelemetry-kube-stack/ddot/INSTALL.md):

```bash
# Reference values of the guide, pinned to the revision of the migration
OTEL_EXAMPLES_REV=e82050a9c8f090bba199e9cd0ba7fd377afd63e7
curl -sSfLo /tmp/upstream-values.yaml \
  "https://raw.githubusercontent.com/DataDog/opentelemetry-examples/${OTEL_EXAMPLES_REV}/guides/kubernetes/configuration/opentelemetry-kube-stack/upstream/values.yaml"

# The OpenTelemetry Collectors read the keys api-key and dd-site of datadog-secret
kubectl create namespace opentelemetry-operator-system --dry-run=client -o yaml | kubectl apply -f -
kubectl create secret generic datadog-secret --namespace opentelemetry-operator-system \
  --from-literal="api-key=$DD_API_KEY" --from-literal="dd-site=$DD_SITE" \
  --dry-run=client -o yaml | kubectl apply -f -

helm repo add jetstack https://charts.jetstack.io
helm repo add open-telemetry https://open-telemetry.github.io/opentelemetry-helm-charts
helm repo update
# Skip cert-manager when it's already installed
helm upgrade --install cert-manager jetstack/cert-manager --namespace cert-manager --create-namespace \
  --version v1.21.3 --set crds.enabled=true --wait --timeout 5m
helm upgrade --install opentelemetry-kube-stack open-telemetry/opentelemetry-kube-stack \
  --version 0.29.0 \
  --namespace opentelemetry-operator-system \
  --values /tmp/upstream-values.yaml \
  --values k8s-manifests/opentelemetry/values.yaml \
  --set-string "resourceAttributes.deployment\.environment\.name=$DD_ENV"
kubectl rollout status daemonset/opentelemetry-kube-stack-daemon-collector --namespace opentelemetry-operator-system
kubectl rollout status deployment/opentelemetry-kube-stack-cluster-collector --namespace opentelemetry-operator-system
```

Then deploy Storedog as described in [the Kubernetes README](../README.md#deploy-cluster-setup-and-storedog).

## What changes compared to the Datadog Agent and the Datadog SDKs

- **Datadog APM operation names and RED metrics:** the upstream SDKs name the spans with the OpenTelemetry semantic
  conventions, so the RED metrics become `trace.http.server.request.*` for every service, in place of
  `trace.servlet.request.*`, `trace.flask.request.*`, `trace.next.request.*`, `trace.rack.request.*`, and
  `trace.nginx.request.*`. Update the monitors and dashboards that use the former names.
- **Not available without the Datadog SDKs and the Datadog Agent:** the Continuous Profiler, App and API Protection in
  nginx, the Datadog runtime metrics, the Kubernetes events, and the Orchestrator Explorer.
- **`backend` and `worker`:** `opentelemetry-instrumentation-rails` doesn't support Rails 6.1, the version of this
  application, so `config/initializers/opentelemetry.rb` inserts the Rack middleware, and the ActiveRecord and Action
  Pack spans are missing. The Datadog APM resource of the server spans is `GET`, without the route.

## Roll back

Revert the migration commits, or apply the manifests of the commit before the migration, for example
`git show <commit>:k8s-manifests/storedog-app/deployments/ads.yaml | envsubst | kubectl apply -n storedog -f -`, with the
images built from that commit, and the Datadog Agent of `k8s-manifests/datadog/datadog-agent.yaml` of that commit.
