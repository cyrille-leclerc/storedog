# Variables used to render k8s-manifests with envsubst on this local cluster (Rancher Desktop k3s, arm64).
# Images are built locally into the Docker engine shared with k3s: no registry.
export REGISTRY_URL=storedog-local
export SD_TAG=dev
export DD_ENV=storedog-upstream
export DD_VERSION_ADS=1.0.0
export DD_VERSION_ADS_PYTHON=1.0.0
export DD_VERSION_BACKEND=1.0.0
export DD_VERSION_DISCOUNTS=1.0.0
export DD_VERSION_NGINX=1.28.0
export NEXT_PUBLIC_DD_VERSION_FRONTEND=1.0.0
export ENABLE_SSL=false
