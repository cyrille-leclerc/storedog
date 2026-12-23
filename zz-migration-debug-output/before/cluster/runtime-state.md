# State before the migration

| Service | Language | SDK | Sends to | APM operation names |
|---|---|---|---|---|
| `store-ads` | Java 17 | `dd-java-agent` 1.70.0 | Datadog Agent | `servlet.request`, `spring.handler`, `postgresql.query` |
| `store-discounts` | Python 3.11 | `ddtrace` 4.16.1, `ddtrace-run` | Datadog Agent | `flask.request`, `postgres.query` |
| `store-frontend-api` | Node.js 24.24.0, Next.js 12.3.7 | `dd-trace` 6.23.0 | Datadog Agent | `web.request`, `next.request` |
| `store-backend`, `store-worker` | Ruby | Datadog SDK | Datadog Agent | `rack.request`, `postgres.query` |
| `service-proxy` | nginx | Datadog module | Datadog Agent | `nginx.request` |

- **Logs:** the Datadog Agent collects the standard output, with trace IDs.
- **Runtime metrics:** `jvm.heap_memory`, `runtime.python.mem.rss`, `runtime.node.mem.heap_used`.
- **Datadog assets:** no monitor, SLO or dashboard of the organization references these services.
- **Repository against the cluster:** same, except the local deviations (`diff/repo-vs-cluster.txt`).

## Issues that existed before the migration

- `discounts` can start before the socket of the Datadog Agent exists. It then sends its traces to `localhost` and loses them until it restarts. It was restarted at 09:43:30 for the baseline.
- The readiness probe of `frontend` requests `/`, which calls `frontend` again through `service-proxy`. The pod can't become ready while its Service has no ready pod.
- `/api/ads` answers 404.
- `discounts` runs about 205 PostgreSQL queries per request, before and after.
- `ads` logs `"agent_error":true` for `localhost:8126` when it starts on Kubernetes, before and after. Its traces before the migration, and its profiles, still arrive.
- Docker Compose didn't pass `DD_SITE` to the Datadog Agent. The first commit of the pull request fixes it.
