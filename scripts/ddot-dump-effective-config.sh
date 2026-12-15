#!/usr/bin/env bash
# Dumps the effective configuration of the running Storedog containers to zz-migration-debug-output/, to review the
# DDOT migration of docker-compose.yml: environment variables, SDK startup configuration, DDOT Collector configuration,
# and the rendered Compose configuration. The README.md of that folder is kept.
#
#   scripts/ddot-dump-effective-config.sh [compose project name, default: storedog]
#
# Secrets are redacted: the values of the variables whose name contains KEY, TOKEN, PASSWORD, or SECRET, and the
# rendered Compose configuration uses placeholder values instead of the .env file.
set -euo pipefail

PROJECT="${1:-storedog}"
cd "$(dirname "$0")/.."
OUT=zz-migration-debug-output
mkdir -p "$OUT"
find "$OUT" -mindepth 1 ! -name README.md -delete
mkdir -p "$OUT/env" "$OUT/sdk-startup" "$OUT/ddot-collector"

redact() {
  sed -E 's/^([A-Za-z0-9_]*(KEY|TOKEN|PASSWORD|SECRET)[A-Za-z0-9_]*)=.*/\1=<redacted>/'
}

# Rendered Compose configuration, with placeholders instead of the secrets of .env
placeholder_env="$(mktemp)"
trap 'rm -f "$placeholder_env"' EXIT
printf 'DD_API_KEY=<redacted>\nDD_SITE=datadoghq.eu\nDD_ENV=development\nDD_HOSTNAME=development-host\nENABLE_SSL=false\n' > "$placeholder_env"
docker compose --env-file "$placeholder_env" -f docker-compose.yml config \
  | sed -E 's/^( *[A-Za-z0-9_]*(KEY|TOKEN|PASSWORD|SECRET)[A-Za-z0-9_]*): .*/\1: <redacted>/' \
  > "$OUT/docker-compose.rendered.yml"

# Image, command, and environment of each container
for container in $(docker ps --filter "label=com.docker.compose.project=$PROJECT" --format '{{.Names}}' | sort); do
  service="$(docker inspect "$container" --format '{{index .Config.Labels "com.docker.compose.service"}}')"
  {
    echo "# $container"
    docker inspect "$container" --format 'image: {{.Config.Image}}{{"\n"}}image id: {{.Image}}{{"\n"}}entrypoint: {{json .Config.Entrypoint}}{{"\n"}}command: {{json .Config.Cmd}}'
    echo
    echo "## Environment (DD_*, OTEL_*, and the language loaders), secrets redacted"
    docker exec "$container" env 2>/dev/null | grep -E '^(DD_|OTEL_|JAVA_TOOL_OPTIONS|NODE_OPTIONS|PYTHONPATH)' | redact | sort || true
  } > "$OUT/env/$service.txt"
done

# Startup configuration lines of the SDKs
for service in ads frontend; do
  docker logs "$PROJECT-$service-1" 2>&1 | grep -m1 'DATADOG TRACER CONFIGURATION' > "$OUT/sdk-startup/$service.log" || true
done
# ddtrace doesn't log its configuration at startup by default: print it with ddtrace-run --info
docker exec "$PROJECT-discounts-1" ddtrace-run --info 2>&1 | sed -E $'s/\x1b\\[[0-9;]*m//g' > "$OUT/sdk-startup/discounts.txt" || true
docker exec "$PROJECT-discounts-1" pip list 2>/dev/null | grep -iE '^(ddtrace|opentelemetry)' > "$OUT/sdk-startup/discounts-packages.txt" || true

# DDOT Collector: input configuration, and the components and warnings of its startup
cp services/ddot-collector/config.yaml "$OUT/ddot-collector/config.yaml"
docker logs "$PROJECT-ddot-collector-1" 2>&1 \
  | grep -E 'dd-autoconfigured|is ignored in the embedded collector|Everything is ready|WARN|ERROR' \
  | grep -vE 'converting value from' | head -100 > "$OUT/ddot-collector/startup.log" || true

echo "Wrote $OUT/"
