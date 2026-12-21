ARG NGINX_VERSION=1.28.0

# The -otel variant of the official nginx image ships the nginx OpenTelemetry module, ngx_otel_module
# (https://nginx.org/en/docs/ngx_otel_module.html), in place of the nginx-datadog module.
FROM nginx:$NGINX_VERSION-otel

RUN apt-get update \
  && apt-get install -y gettext-base curl \
  && apt-get clean \
  && rm -rf /var/lib/apt/lists/*

COPY nginx.conf /etc/nginx/nginx.conf
COPY default.conf.template /etc/nginx/conf.d/default.conf.template
COPY status.conf /etc/nginx/conf.d/status.conf
COPY loading.html /usr/share/nginx/html/loading.html
COPY docker-entrypoint.sh /docker-entrypoint.sh

RUN chmod +x /docker-entrypoint.sh

ENTRYPOINT ["/docker-entrypoint.sh"]
