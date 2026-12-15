# Effective runtime state captured 2026-12-10T19:50:28Z, context rancher-desktop

## deploy/ads — process env (DD_*, OTEL_*, JAVA_TOOL_OPTIONS, NODE_OPTIONS; secrets excluded)
DD_ENV=storedog-k8s
DD_GIT_COMMIT_SHA=
DD_GIT_REPOSITORY_URL=
DD_PROFILING_ALLOCATION_ENABLED=true
DD_PROFILING_ENABLED=true
DD_PROFILING_TIMELINE_ENABLED=true
DD_RUNTIME_METRICS_ENABLED=true
DD_SERVICE=store-ads
DD_VERSION=1.0.0
## deploy/ads — PID 1 command
java -javaagent:/usr/app/dd-java-agent.jar -jar store-ads.jar 

## deploy/backend — process env (DD_*, OTEL_*, JAVA_TOOL_OPTIONS, NODE_OPTIONS; secrets excluded)
DD_ENV=storedog-k8s
DD_GIT_COMMIT_SHA=
DD_GIT_REPOSITORY_URL=
DD_PROFILING_ALLOCATION_ENABLED=true
DD_PROFILING_ENABLED=true
DD_PROFILING_TIMELINE_ENABLED=true
DD_RUNTIME_METRICS_ENABLED=true
DD_SERVICE=store-backend
DD_VERSION=1.0.0
## deploy/backend — PID 1 command
puma 5.6.2 (tcp://0.0.0.0:4000) [app]              

## deploy/discounts — process env (DD_*, OTEL_*, JAVA_TOOL_OPTIONS, NODE_OPTIONS; secrets excluded)
DD_ENV=storedog-k8s
DD_GIT_COMMIT_SHA=
DD_GIT_REPOSITORY_URL=
DD_PROFILING_ALLOCATION_ENABLED=true
DD_PROFILING_ENABLED=true
DD_PROFILING_TIMELINE_ENABLED=true
DD_RUNTIME_METRICS_ENABLED=true
DD_SERVICE=store-discounts
DD_VERSION=1.0.0
## deploy/discounts — PID 1 command
/usr/bin/dumb-init -- sh -c ddtrace-run flask run --port=2814 --host=0.0.0.0 

## deploy/frontend — process env (DD_*, OTEL_*, JAVA_TOOL_OPTIONS, NODE_OPTIONS; secrets excluded)
DD_ENV=storedog-k8s
DD_GIT_COMMIT_SHA=
DD_GIT_REPOSITORY_URL=
DD_PROFILING_ALLOCATION_ENABLED=true
DD_PROFILING_ENABLED=true
DD_PROFILING_TIMELINE_ENABLED=true
DD_RUNTIME_METRICS_ENABLED=true
DD_SERVICE=store-frontend-api
DD_VERSION=1.0.0
## deploy/frontend — PID 1 command
npm run prod                     

## deploy/worker — process env (DD_*, OTEL_*, JAVA_TOOL_OPTIONS, NODE_OPTIONS; secrets excluded)
DD_ENV=storedog-k8s
DD_GIT_COMMIT_SHA=
DD_GIT_REPOSITORY_URL=
DD_PROFILING_ALLOCATION_ENABLED=true
DD_PROFILING_ENABLED=true
DD_PROFILING_TIMELINE_ENABLED=true
DD_RUNTIME_METRICS_ENABLED=true
DD_SERVICE=store-worker
DD_VERSION=1.0.0
## deploy/worker — PID 1 command
sidekiq 6.4.0 app [0 of 2 busy]                            

## deploy/service-proxy — process env (DD_*, OTEL_*, JAVA_TOOL_OPTIONS, NODE_OPTIONS; secrets excluded)
DD_ENV=storedog-k8s
DD_SERVICE=service-proxy
DD_TRACE_AGENT_URL=unix:///var/run/datadog/apm.socket
DD_VERSION=1.28.0
## deploy/service-proxy — PID 1 command
nginx: master process nginx -g daemon off; 

## SDK versions
ads: dd-java-agent 1.69.1; openjdk version "17.0.21.1" 2026-11-17
frontend: dd-trace 6.23.0, next 12.3.7, node v24.24.0
discounts: ddtrace 4.16.1, Python 3.11.13
backend/worker: datadog gem 2.42.0, ruby 3.1.7p261 (2025-03-26 revision 0a3704f218) [aarch64-linux]
service-proxy: nginx version: nginx/1.28.0 + ngx_http_datadog_module

## Memory usage (kubectl top)
NAME                             CPU(cores)   MEMORY(bytes)   
ads-6f9cf79ddd-xg2xh             7m           363Mi           
backend-66bb456999-lp52t         41m          610Mi           
discounts-76d58676cc-vjh94       3m           117Mi           
frontend-769cf97884-nz2cp        8m           255Mi           
postgres-0                       2m           231Mi           
redis-0                          1m           22Mi            
service-proxy-5c8b6f558f-pf6bw   1m           19Mi            
worker-795fdd46cf-nfxvz          23m          309Mi           

## Datadog Agent hostname
lima-rancher-desktop

## Datadog Agent checks
      Instance ID: cloud_hostinfo [OK]
      Total Runs: 182
      Instance ID: container [OK]
      Total Runs: 182
      Instance ID: container_image [OK]
      Instance ID: container_lifecycle [OK]
      Instance ID: cpu [OK]
      Total Runs: 182
    datadog_cluster_agent (6.6.0)
      Instance ID: datadog_cluster_agent:2fdfb0ba95fe94d6 [OK]
      Total Runs: 179
      Instance ID: discovery [OK]
      Total Runs: 46
      Instance ID: disk:67cc0574430a16ba [OK]
      Total Runs: 182
      Instance ID: docker [OK]
      Total Runs: 182
      Instance ID: file_handle [OK]
      Total Runs: 182
      Instance ID: io [OK]
      Total Runs: 182
      Instance ID: kubelet [OK]
      Total Runs: 137
      Instance ID: load [OK]
      Total Runs: 182
      Instance ID: memory [OK]
      Total Runs: 182
      Instance ID: network [OK]
      Total Runs: 182
    nginx (10.0.0)
      Instance ID: nginx:c37b6fc24e7dc0f6 [OK]
      Total Runs: 136
      Instance ID: ntp:3c427a42a70bbf8 [OK]
      Total Runs: 4
    openmetrics (7.4.1)
      Instance ID: openmetrics:datadog.operator:4b953f4121202a9 [OK]
      Total Runs: 182
      Instance ID: orchestrator_kubelet_config:45ec97f32309a951 [OK]
      Total Runs: 5
      Instance ID: orchestrator_pod:888ebc42a3817b00 [OK]
      Total Runs: 182
    postgres (23.14.0)
      Instance ID: postgres:d077df934fafb542 [OK]
      Total Runs: 165
    redisdb (8.10.0)
      Instance ID: redisdb:bb1b0c0e03bcaf90 [OK]
      Total Runs: 165
      Instance ID: telemetry [OK]
      Total Runs: 182
      Instance ID: uptime [OK]
      Total Runs: 182

## APM services of kube_cluster_name:storedog-k8s, last 1h (service env version)
     40 service-proxy storedog-k8s 1.28.0
      1 store-ads storedog-k8s dev
    290 store-backend storedog-k8s 1.0.0
    152 store-frontend-api storedog-k8s 1.0.0
     17 store-worker storedog-k8s 1.0.0

## APM operation names before the migration, per migrated service (last 1h sample: count operation span.kind)
### store-ads
     56 postgresql.query client
### store-frontend-api
    130 http.request client
     98 tcp.connect client
     98 dns.lookup client
     87 web.request server
     87 next.request server
### store-discounts
