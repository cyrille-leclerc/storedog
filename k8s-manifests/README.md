# Storedog Kubernetes Deployment

This directory contains all the Kubernetes manifests for deploying the Storedog application.

## Directory Structure

The manifests are split into logical groups and subdirectories as follows:

```
k8s-manifests/
├── cluster-setup/
│   ├── provisioner/
│   └── storage/
├── datadog/
└── storedog-app/
    ├── configmaps/
    ├── secrets/
    ├── deployments/
    └── statefulsets/
```

- **`cluster-setup/`**: Manifests for cluster-wide components (storage and provisioner).
- **`datadog/`**: Datadog agent manifest for observability.
- **`storedog-app/`**: All manifests for the Storedog application, organized by resource type (configmaps, secrets, deployments, statefulsets).

## Cluster Prerequisites

This deployment requires a cluster-level storage provisioner to function on a non-cloud or local Kubernetes setup. The manifests are included in the `cluster-setup/` directory.

### Storage

A storage provisioner is required for the PostgreSQL and Redis `StatefulSet`s. This repository includes manifests for the **Rancher Local Path Provisioner** and a default `StorageClass` to use it.

### HTTP access

The `service-proxy` (nginx) `Deployment` uses the pod's `hostNetwork` so it listens on port 80 on the node where the pod is scheduled. Open the app using that node's IP address or hostname (no separate Ingress controller).

## Using a Local Registry

For a standard Kubernetes cluster, you'll need to set up a local registry that your cluster can access:

> [!NOTE]
> This step is only required on worker nodes because they are the ones that pull and run containers.

1. Start a local Docker registry:

```bash
docker run -d -p 5000:5000 --restart=always --name registry registry:2
```

2. Configure worker nodes to trust the insecure registry:

- On each WORKER node only (not needed on control plane), add the following to `/etc/docker/daemon.json`:

```json
{
   "insecure-registries": ["localhost:5000"]
}
```

- Restart Docker on each WORKER node:

```bash
sudo systemctl restart docker
```

3. Build and push **ALL** images to local registry:

```bash
REGISTRY_URL=localhost:5000; find ./services -name Dockerfile | while read dockerfile; do context_dir=$(dirname "$dockerfile"); image_name=$(echo "$context_dir" | sed 's|^\./services/||; s|/|-|g'); full_tag="$REGISTRY_URL/$image_name:latest"; echo "Building $full_tag from $context_dir"; docker build -t "$full_tag" "$context_dir" && docker push "$full_tag"; done
```

> [!IMPORTANT]
> Building and pushing containers to the local registry needs to be done on the worker node.

4. You may want to rebuild one service while testing. It helps to export the `REGISTRY_URL` so you don't need to keep setting it.

```bash
export REGISTRY_URL=localhost:5000
```

```bash
SERVICE_NAME=discounts
docker build -t $REGISTRY_URL/$SERVICE_NAME:latest ./services/$SERVICE_NAME && docker push $REGISTRY_URL/$SERVICE_NAME:latest
```

## Prerequisites

Before deploying, ensure you have the following tools installed:

- **kubectl** (v1.20+ recommended): For interacting with your Kubernetes cluster.
- **helm** (v3+): For installing the Datadog Operator.
- **docker**: For building and pushing container images.
- **envsubst**: For substituting environment variables in manifest files.

You should also have access to a running Kubernetes cluster (local or cloud) and sufficient permissions to create namespaces, deployments, and cluster-wide resources.

## Environment Variables Reference

The deployment process uses several environment variables to template image locations, tags, and configuration. Below is a summary:

| Variable                      | Description                                 | Example                        |
|-------------------------------|---------------------------------------------|---------------------------------|
| `REGISTRY_URL`                | Container registry base URL                 | `localhost:5000`               |
| `SD_TAG`                      | Storedog image tag/version                  | `latest`                       |
| `DD_ENV`                      | Datadog environment                         | `storedog-k8s`                 |
| `DD_VERSION_ADS`              | Version tag for ads service                 | `1.0.0`                        |
| `DD_VERSION_ADS_PYTHON`       | Version tag for ads Python service (optional) | `1.0.0`                        |
| `DD_VERSION_BACKEND`          | Version tag for backend & worker services   | `1.0.0`                        |
| `DD_VERSION_DISCOUNTS`        | Version tag for discounts service           | `1.0.0`                        |
| `DD_VERSION_NGINX`            | Version tag for nginx                       | `1.0.0`                        |
| `ENABLE_SSL`                  | Enables TLS on the `service-proxy` (nginx) pod. `true` or `false` | `true`           |
| `NEXT_PUBLIC_DD_VERSION_FRONTEND` | Version tag for frontend service        | `1.0.0`                        |
| `DD_API_KEY`                  | Datadog API key (for secret creation)       | `<your-datadog-api-key>`        |
| `DD_APP_KEY`                  | Datadog App key (for secret creation)       | `<your-datadog-app-key>`        |
| `DD_APPLICATION_ID`           | Datadog RUM application ID (for secret creation) | `<your-datadog-rum-application-id>` |
| `DD_CLIENT_TOKEN`             | Datadog RUM client token (for secret creation) | `<your-datadog-rum-client-token>` |

Set these variables in your shell before running the deployment commands. See the deployment steps below for usage examples.

## Deployment Steps

The Storedog manifest files use two variables to set the container registry URL and the version tag. The default is to use the localhost registry and `latest`. Set these environment variables accordingly when using a different registry location and tag version.

**Local registry**:

```bash
export REGISTRY_URL=localhost:5000
export SD_TAG=latest
```

**Hosted containers**:

```bash
export REGISTRY_URL="ghcr.io/datadog/storedog"
export SD_TAG=1.5.0
```

### Set environment variables for Storedog

```bash
export DD_ENV=storedog-k8s
export DD_VERSION_ADS=1.0.0
export DD_VERSION_ADS_PYTHON=1.0.0
export DD_VERSION_BACKEND=1.0.0
export DD_VERSION_DISCOUNTS=1.0.0
export DD_VERSION_NGINX=1.28.0
export NEXT_PUBLIC_DD_VERSION_FRONTEND=1.0.0
export ENABLE_SSL=${ENABLE_SSL:-true}
```

> [!IMPORTANT]
> Always export `ENABLE_SSL` before you run `envsubst` on `storedog-app/deployments/nginx.yaml`. If `ENABLE_SSL` is unset, `envsubst` writes an empty value and the `service-proxy` pod starts with SSL disabled and no error.

The Datadog environment variable `DD_ENV` is set in two places. Update both values as needed. The commands below uses `envsubst` to update the variable values in place before applying the definition file.

* The `datadog/datadog-agent.yaml` file on line 19.
* The `storedog-app/configmaps/storedog-config.yaml` file on line 22.

> [!IMPORTANT]
> These values should match.

### SSL/TLS on the service-proxy

SSL is enabled by default. When `ENABLE_SSL=true`, the `service-proxy` pod needs a certificate and key. It downloads them from GCP instance metadata, which Instruqt provides when the VM has `provision_ssl_certificate: true`. If no certificate is available, the pod exits with an error and goes into `CrashLoopBackOff`. See [SSL/TLS on the service proxy](../README.md#ssltls-on-the-service-proxy) in the root README for the Instruqt `config.yml` example.

To run on a local cluster (for example, kind or minikube) that has no GCP instance metadata, disable SSL in your shell before you run the deploy commands below. You don't need to edit any manifest files:

```bash
export ENABLE_SSL=false
```

To test TLS on a local cluster instead, keep `ENABLE_SSL=true` and mount a certificate and key into the `service-proxy` container at `/etc/nginx/certs/cert.pem` and `/etc/nginx/certs/key.pem`.

### Deploy the Datadog Operator

1. Install the Datadog Operator with Helm:

```bash
helm repo add datadog https://helm.datadoghq.com
helm repo update
helm install datadog-operator datadog/datadog-operator
```

2. Create a Kubernetes secret with your Datadog API and app keys:

```bash
kubectl create secret generic datadog-secret \
  --from-literal api-key=${DD_API_KEY} \
  --from-literal app-key=${DD_APP_KEY}
```

3. Apply the Datadog Agent definition and use `envsubst` to substitute the environment variable in the definition file.
   Then apply the permissions of the DDOT Collector bundled in the Datadog Agent (see
   [OpenTelemetry mode of the Datadog SDKs](#opentelemetry-mode-of-the-datadog-sdks)).

```bash
envsubst < k8s-manifests/datadog/datadog-agent.yaml | kubectl apply -f -
kubectl apply -f k8s-manifests/datadog/otel-collector-rbac.yaml
```

### Deploy Cluster Setup and Storedog

The storedog-app definition files contain variables which need to be set before applying them to the cluster. The command below uses `envsubst` to substitute the environment variable in the definition file.

1. **Deploy Cluster Components (one-time setup per cluster):**

Install the storage provisioner.

```bash
kubectl apply -R -f k8s-manifests/cluster-setup/
```

2. **Deploy the Storedog Application:**

The following command creates a `storedog` namespace.

```bash
kubectl create namespace storedog
```

> [!IMPORTANT]
> If you use a different namespace, be sure to change the namespace name in all commands.
> Also change it in the `ENC[k8s_secret@storedog/...]` password of the PostgreSQL check in
> `storedog-app/statefulsets/postgres.yaml`, which Database Monitoring reads.

3. **Create Secrets for Datadog RUM:**

The following command creates a Kubernetes secret with your Datadog RUM app id and client token keys:

```bash
kubectl create secret generic datadog-secret \
  --from-literal=dd_application_id=${DD_APPLICATION_ID} \
  --from-literal=dd_client_token=${DD_CLIENT_TOKEN} \
  -n storedog
```

4. **Deploy the Storedog Application:**

The following command deploys all application components.

```bash
for file in k8s-manifests/storedog-app/**/*.yaml; do envsubst < "$file" | kubectl apply -n storedog -f -; done
```

   - **Apply manifest changes to one service:**

      While testing, you might change one manifest file. Rather than update all at once, you can apply the change like this.

      ```bash
      envsubst < k8s-manifests/storedog-app/deployments/backend.yaml | kubectl apply -n storedog -f -
      ```

5. **Deploy Puppeteer:**

The following command creates a `fake-traffic` namespace.

```bash
kubectl create namespace fake-traffic
```

6. **Deploy Puppeteer:**

> [!IMPORTANT]
> If you're using a namespace other than `storedog`, you must edit the `STOREDOG_URL` in `puppeteer.yaml`.

The following command sets variables and deploys Puppeteer.

```bash
envsubst < k8s-manifests/fake-traffic/puppeteer.yaml | kubectl apply -f -
```

## OpenTelemetry mode of the Datadog SDKs

On Kubernetes, the `ads` (Java), `discounts` (Python), and `frontend` (Node.js) services run their Datadog SDK in its
OpenTelemetry mode, the DDOT SDKs: they send their traces, metrics, and logs over OTLP to the DDOT Collector bundled in
the Datadog Agent of their node (`spec.features.otelCollector` in `datadog/datadog-agent.yaml`). The migration follows
[Adapt an existing setup to DDOT](https://github.com/DataDog/opentelemetry-examples/blob/main/guides/kubernetes/configuration/opentelemetry-kube-stack/ddot/ADAPT-EXISTING-CONFIG.md):

- **Destination:** `OTEL_EXPORTER_OTLP_ENDPOINT` in the deployments points to the local `datadog-agent` Service, which
  reaches the Datadog Agent of the same node. `DD_AGENT_HOST` points to the same Service for the features that use the
  Datadog Agent, such as Remote Configuration and the Continuous Profiler. The deployments keep the Datadog Agent's
  socket directory, `/var/run/datadog`, for DogStatsD.
- **Service identity:** the `resource.opentelemetry.io/service.name`, `resource.opentelemetry.io/service.version`,
  and `resource.opentelemetry.io/deployment.environment.name` annotations of the pod template are the source of the
  identity, following the
  [OpenTelemetry Kubernetes conventions](https://opentelemetry.io/docs/specs/semconv/non-normative/k8s-attributes/).
  The deployments read them into `OTEL_SERVICE_NAME` and `OTEL_RESOURCE_ATTRIBUTES` with the downward API, and the
  `k8s_attributes` processor of the DDOT Collector reads them too. The `tags.datadoghq.com/*` labels repeat the same
  values for the telemetry that the Datadog Agent collects about the containers. `DD_SERVICE`, `DD_VERSION`, and
  `DD_ENV` stay in the deployments, to avoid any regression: they read the labels with the downward API, and their
  comment says that they can be removed. The service names and environment are unchanged.
- **Log source:** the `resource.opentelemetry.io/datadog.log.source` annotation repeats the `source` of the
  `ad.datadoghq.com/<container>.logs` annotation. Datadog maps the `datadog.log.source` resource attribute to the
  `source` tag, which selects the log integration pipeline.
- **Logs:** the Datadog Agent keeps tailing the container logs. `discounts` sets `DD_LOGS_OTEL_ENABLED=false`, because
  the Python SDK would also export the records of the `logging` module over OTLP, and they'd reach Datadog twice.
- **Admission Controller:** the `admission.datadoghq.com/enabled: "false"` label stops the Datadog Cluster Agent's
  Admission Controller from injecting `DD_*` variables into these pods.
- **SDK versions:** the OpenTelemetry mode needs `dd-java-agent` 1.68.0 or later, pinned in `services/ads/java/Dockerfile`,
  and `ddtrace` 4.17.0 or later, with the `opentelemetry-sdk` and `opentelemetry-exporter-otlp` packages, in
  `services/discounts/requirements.txt`. `dd-trace` 6.23.0 of the frontend already supports it. Deploy images built
  from this branch: images built before it don't support every setting.
- **Unchanged services:** `backend` and `worker` (Ruby) and `service-proxy` (nginx) keep the Datadog SDK in its default
  mode: Ruby and the nginx module have no OpenTelemetry mode. Their traces stay connected with the other services
  through the W3C Trace Context headers, which the recent versions of the Datadog SDKs and of the nginx module send
  and read by default.
- **Trace sampling:** without sampling settings, the SDKs keep all the traces in OTLP mode, and the Datadog Agent's
  sampling rates no longer apply. Compare `datadog.estimated_usage.apm.ingested_spans` before and after the switch, and
  set `DD_TRACE_SAMPLE_RATE` or `DD_TRACE_SAMPLING_RULES` if needed.
- **Docker Compose:** the Compose files keep the Datadog SDKs in their default mode, because the Compose Datadog Agent
  doesn't run the DDOT Collector. Keep this difference when you sync the Compose files and the manifests.

To switch a service back to the default mode, remove the OpenTelemetry environment variables, the
`admission.datadoghq.com/enabled: "false"` label, and the `resource.opentelemetry.io/*` annotations from its
deployment, and apply it again. `DD_SERVICE`, `DD_ENV`, and `DD_VERSION` stay, read from the `tags.datadoghq.com/*`
labels.

To check a migrated service, look at its effective configuration, then at its traces, metrics, and logs in Datadog:

```bash
kubectl exec -n storedog deploy/ads -- env | grep -E '^(DD|OTEL)_'
kubectl logs -n default daemonset/datadog-agent -c otel-agent | grep -i -E 'error|forbidden'
```

## Database Monitoring

The Datadog Agent monitors PostgreSQL with [Database Monitoring](https://docs.datadoghq.com/database_monitoring/setup_postgres/selfhosted/):

- The `postgres` image already has the setup that Database Monitoring needs: `services/postgres/db/restore.sql`
  creates the `datadog` user, its schema, its explain function, and `pg_stat_statements`, and
  `services/postgres/postgresql.conf` loads `pg_stat_statements`.
- The check of `storedog-app/statefulsets/postgres.yaml` sets `"dbm": true`, and reads the password of the `datadog`
  user from the `postgres-datadog` Secret of `storedog-app/secrets/postgres-datadog.yaml`, with the
  [secrets backend](https://docs.datadoghq.com/agent/configuration/secrets-management/) of the Datadog Agent:
  `spec.global.secretBackend` in `datadog/datadog-agent.yaml`. The same file has the Role and the RoleBinding that let
  the Datadog Agent read the Secret.
- `ads`, `discounts`, `backend`, and `worker`, which query PostgreSQL, set `DD_DBM_PROPAGATION_MODE=full`, so that
  their queries link to their traces.

## Troubleshooting

- Reset the all Storedog:

> [!NOTE]
> You only need to delete the application's namespace. The cluster components can remain installed.

```bash
kubectl delete namespace storedog
```

- Restart one service:

```bash
kubectl rollout restart deployment -n storedog ads
```

- Check pod status in the namespace:

```bash
kubectl get pods -n storedog
```

- Check pod logs:

```bash
kubectl logs <pod-name> -n storedog
```

- Check service status:

```bash
kubectl get services -n storedog
```

- Check Persistent Volume Claims:

```bash
kubectl get pvc -n storedog
```

*The status should be `Bound`.*

Check the logs for cluster components (if issues persist):

```bash
# Storage Provisioner Logs
kubectl logs -n local-path-storage -l app=local-path-provisioner
```
