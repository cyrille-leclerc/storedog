# Variables used to render the Kubernetes manifests (SD_TAG=base before, ddot after). The keys came from an untracked .env
export K8S_CLUSTER_NAME=storedog-k8s
export KUBECONTEXT=rancher-desktop
export REGISTRY_URL=storedog-dryrun
export SD_TAG=ddot
export DD_ENV=storedog-skill-k8s
export DD_VERSION_ADS=1.0.0
export DD_VERSION_ADS_PYTHON=1.0.0
export DD_VERSION_BACKEND=1.0.0
export DD_VERSION_DISCOUNTS=1.0.0
export DD_VERSION_NGINX=1.28.0
export NEXT_PUBLIC_DD_VERSION_FRONTEND=1.0.0
export ENABLE_SSL=false

# Docker Compose
export DD_ENV=storedog-skill-compose DD_HOSTNAME=storedog-skill-compose-host ENABLE_SSL=false FRONTEND_COMMAND="npm run prod" DD_SITE=datadoghq.eu
