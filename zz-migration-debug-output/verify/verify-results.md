# Checks after the change

| Check | Result | Source |
|---|---|---|
| The guide was loaded before any edit | Pass | Agent's transcript |
| Both Compose files are valid | Pass | `docker compose config` |
| DDOT SDK active in `ads` and `discounts` | Pass | `sdk-startup/` |
| Traces reach the DDOT Collector from both services | Pass | `received-by-ddot-collector.txt` |
| Metrics reach the DDOT Collector: `jvm.*` from `ads`, `cpython.gc.*` and `process.*` from `discounts` | Pass | DDOT Collector debug output |
| Every monotonic sum is delta: 27 of 27 for `ads`, 35 of 35 for `discounts` | Pass | DDOT Collector debug output |
| No log arrives over OTLP, so `dd-agent` is the only path | Pass | DDOT Collector debug output |
| Log lines have trace and span IDs: 34 of 34 lines of `discounts` match a captured span, 18 of 40 for `ads` | Partial | Agent's report. It attributes the other 22 lines to requests sent before it recreated the DDOT Collector |
| The DDOT Collector computes the APM RED metrics, and `dd-agent` computes none for these services | Pass | Agent's report |
| No setting in code, and no secret in the change | Pass | Agent's report |
| Arrival in Datadog | **Not checked** | Placeholder API key: 403 |
| Request counts against an access log | **Not checked** | `service-proxy` didn't run |
| Profiles | **Not checked** | |
| The development Compose file, running | **Not checked** | Only rendered |

The skill's own scale has four levels. This run reached level 2, "the app ran", because the DDOT Collector couldn't export to Datadog.
