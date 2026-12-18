# dd-apm DDOT migration findings

We ran the `dd-apm` skill end to end on Storedog: we moved three services from the Datadog SDKs to the DDOT SDKs, with
a standalone DDOT Collector in "APM only" mode. The migration worked and every `verify-otel` check passed. These are
the problems the skills and the guide caused or missed along the way, each with evidence and a suggested fix.

| | |
|---|---|
| Skill | `chore/dd-apm-otel-bump-guide-rev` @ `3364e30` |
| Guide revision | `5c00057` (DataDog/opentelemetry-examples) |
| Path run | `adapt-otel` Steps 1–4, `verify-otel` Steps 1–6 |
| Cluster | Rancher Desktop k3s v1.36.3, 1 node, arm64 |
| Datadog side | Agent 7.85.5, Operator chart 2.33.0, EU site |
| Installed | OpenTelemetry Kube Stack chart 0.29.0, DDOT Collector 7.86.0, cert-manager v1.21.3 |
| Migrated | Java `dd-java-agent` 1.69.1, Node.js `dd-trace` 6.23.0, Python `ddtrace` 4.17.2 |
| Kept on the Datadog SDK | Ruby `datadog` 2.42.0, `nginx-datadog` |

Statuses: **reproduced** = seen and checked, **observed** = seen once, **measured** = numbers taken, **likely** =
inferred and not triggered.

## All findings

| ID | Severity | Where | Finding |
|---|---|---|---|
| [F1](#f1-runtime-metrics-check-groups-by-a-tag-datadog-doesnt-keep) | High | verify-otel Step 4 | The runtime-metric check groups by `k8s.pod.name`, which returns N/A |
| [F2](#f2-chart-version-check-points-at-a-deprecated-script) | High | adapt-otel Step 2 | The chart-version check reads a deprecated `install` wrapper that has no versions |
| [F3](#f3-apm-only-edits-leave-declared-receivers-with-nothing-to-read) | Medium | Guide C-14, APM only | The APM-only edits leave receivers declared whose presets are off |
| [F4](#f4-router-has-no-migrate-trigger) | Medium | dd-apm router | "Migrate" isn't a trigger: a Datadog-SDK-only repo routes to SSI |
| [F5](#f5-the-agent-address-assumes-one-namespace-and-socket-setups-arent-covered) | Medium | Guide S-02, S-08 | The Agent address hardcodes the `datadog` namespace, and apps on the Agent's socket aren't covered |
| [F6](#f6-no-fallback-when-the-load-generator-cant-run) | Medium | adapt-otel Step 1, verify-otel Step 2 | No fallback when the repo's load generator can't run, such as an amd64 image on arm64 |
| [F7](#f7-sub-skill-paths-assume-one-install-location) | Medium | All sub-skills | Sub-skill paths are hardcoded to `.claude/skills/dd-apm/` |
| [F8](#f8-java-startup-line-hides-the-socket) | Low | verify-otel Step 1 | The Java startup line shows `localhost:8126` while the SDK uses the socket |
| [F9](#f9-java-memory-advice-assumes-a-new-agent) | Low | adapt-otel Step 3 | The Java memory advice overestimates when `dd-java-agent` already runs |
| [F10](#f10-nodejs-http--fetch-pairs-look-like-a-duplicate) | Low | verify-otel Step 5 | Node.js `http` + `fetch` client span pairs look like a DDOT duplicate |
| [F11](#f11-trace-lookup-from-a-log-usually-finds-nothing) | Low | verify-otel Step 4 | Looking up a trace from a log's trace ID usually finds nothing |
| [F12](#f12-daemon-collector-cant-find-container-ids) | Low | Guide reference values | The daemon collector warns that it can't find container IDs |
| [F13](#f13-the-audit-extract-hides-fixes-such-as-the-s-11-labels) | Medium | adapt-otel Steps 2–3 | The audit extract drops the Fix bullets, so the S-11 `tags.datadoghq.com/*` labels were never added |

## High

### F1: Runtime metrics check groups by a tag Datadog doesn't keep

**Status:** reproduced · **Where:** `k8s-otel/verify-otel/SKILL.md`, Step 4, runtime metrics queries

**What happens:** the skill groups OTLP runtime metrics `by {k8s.pod.name}` and says a series without that tag came
through DogStatsD. Datadog renames the attribute to `pod_name` at intake, so every series shows N/A and looks like
DogStatsD, even when it arrived over OTLP.

**Evidence:**

```text
avg:jvm.memory.used{service:store-ads} by {k8s.pod.name}             → k8s.pod.name:N/A
avg:jvm.memory.used{service:store-ads} by {pod_name}                 → pod_name:ads-7b44d7c9cd-th6bj
avg:v8js.memory.heap.used{service:store-frontend-api} by {pod_name}  → pod_name:frontend-668bfb7b5-fc9xq
```

**Suggested fix:** group by `pod_name`. Drop the "no `k8s.pod.name` means DogStatsD" heuristic; tell the transports
apart by SDK and metric family instead (S-07 already says which goes where).

### F2: Chart-version check points at a deprecated script

**Status:** reproduced · **Where:** `k8s-otel/adapt-otel/SKILL.md`, Step 2, `grep -n -- '--version' install`

**What happens:** Step 2 says to compare the installed chart with the version the `install` script installs. The
download loop in "The guide" doesn't fetch `install`. The `ddot/install` file is now a deprecated wrapper with only
`INSTALLER_VERSION=v0.1.0`. The real versions are in the parent folder's `install`, which the skill never downloads.

**Suggested fix:** add `../install` to the download loop of every k8s-otel sub-skill and grep it there. At this
revision it pins cert-manager v1.21.3, datadog-operator 2.33.0, and opentelemetry-kube-stack 0.29.0.

## Medium

### F3: APM-only edits leave declared receivers with nothing to read

**Status:** likely, not reproduced · **Where:** guide C-14 conflicts, "Level 1 for APM only"

**What happens:** C-14 says to turn off the presets and to remove only the `prometheus/cadvisor` receiver and the
`metrics/cadvisor` pipeline. The local copy of the reference values still declares `file_log` (no `include` once the
`logsCollection` preset is off), `host_metrics`, and `kubelet_stats`, plus processors only the cAdvisor pipeline used.
The collector validates every declared component, so `file_log` without `include` is likely to fail at startup.

**Suggested fix:** list every entry to remove in the APM-only variant: `file_log`, `host_metrics`, `kubelet_stats`,
`delta_to_rate/cadvisor`, `transform/cadvisor_labels`, `groupbyattrs`. Or ship an APM-only values overlay with the
guide. Add a render check that each component is both declared and used.

**Note:** we removed these entries before installing, so the failure wasn't observed. With them removed, the chart
rendered and the collector started cleanly: one OTLP receiver, the Datadog connector, no `volumes: null` rejection.
See `diff/collector-values-vs-reference.diff`.

### F4: Router has no "migrate" trigger

**Status:** observed · **Where:** `dd-apm/SKILL.md`, Routing

**What happens:** the OpenTelemetry entry triggers on OTel mentions or OTel already in the repo or cluster. A request
to "test a migration" on a repo with only Datadog SDKs matches none of that, and the tiebreakers then send a Kubernetes
cluster to `k8s-ssi`. Only `adapt-otel`'s own triggers mention moving from the Datadog SDKs to DDOT.

**Suggested fix:** add "migrate from Datadog SDKs to OpenTelemetry/DDOT" to the OpenTelemetry entry. Add a tiebreaker
row: "Datadog SDKs only, user says migrate" → ask whether they mean SSI or DDOT.

### F5: The Agent address assumes one namespace, and socket setups aren't covered

**Status:** observed · **Where:** guide `values.yaml` `instrumentation.env`, S-02, S-08 snippet

**What happens:** the reference sets `DD_AGENT_HOST=datadog-agent.datadog.svc.cluster.local`. Storedog's Agent runs in
`default`. Its apps also reach the Agent through the `/var/run/datadog` hostPath socket, with no `DD_AGENT_HOST`.
Copying S-08 as written would point them at a Service that doesn't exist, and would override the socket the SDK uses
today.

**Suggested fix:** have Step 1 record how each workload reaches the Agent: socket, `DD_AGENT_HOST`, or the Admission
Controller. In S-02, add: when the socket is mounted, keep it and don't set `DD_AGENT_HOST`. Fill in the namespace from
the `DatadogAgent`.

**Result:** we kept the socket. Profiles from all three new pods reached the Agent, and Remote Configuration stayed on.

### F6: No fallback when the load generator can't run

**Status:** reproduced · **Where:** adapt-otel Step 1 baseline, verify-otel Step 2

**What happens:** the skills tell the agent to drive traffic "preferably with the repository's load generator".
Storedog's Puppeteer image is amd64 only. On the arm64 node, Chrome ran under QEMU, crashed repeatedly, and wrote a
core dump per crash (`qemu_chrome_*.core`): about 19 GB in an hour. The node went into `DiskPressure` and the pod was
evicted about 3,000 times. The baseline was taken with no real browser traffic, and nothing in the skill flagged it.

**Suggested fix:** in Step 1, compare the load generator's image architecture with the nodes', and check the node
conditions. Document a fallback: a curl loop over the main routes from a pod. Rancher Desktop on Apple Silicon is a
common test setup, and the guide already names it for a Go known gap.

### F7: Sub-skill paths assume one install location

**Status:** observed · **Where:** `dd-apm/SKILL.md` and every k8s-otel sub-skill

**What happens:** every hand-off says "immediately read `.claude/skills/dd-apm/…`". Run from a checkout of
agent-skills, or from another install directory, that path doesn't exist in the working repository, so the agent has
to guess where the sub-skill is.

**Suggested fix:** use paths relative to the skill's own folder (`k8s-otel/adapt-otel/SKILL.md`), or say once at the
top that paths are relative to the dd-apm skill directory.

## Low

### F8: Java startup line hides the socket

**Status:** observed · **Where:** verify-otel Step 1, DDOT SDK startup line

**What happens:** with `dd-java-agent` 1.69.1 the startup line shows `"agent_url":"http://localhost:8126"` and
`"agent_unix_domain_socket":null`, while profiles do reach the Agent through the socket. Read as written, this
suggests the add-ons are broken. The Node.js SDK shows `unix:///var/run/datadog/apm.socket` correctly.

**Suggested fix:** note in Step 1 that the Java line doesn't show the socket it discovers later. Check the add-ons by
their data instead, for example a profile type from the new pod.

### F9: Java memory advice assumes a new agent

**Status:** measured · **Where:** adapt-otel Step 3, "Memory of the Java workloads"

**What happens:** the skill says the DDOT Java agent adds about 100 to 150 MiB, and we raised the ads limit from 512
to 768 MiB. ads already ran `dd-java-agent` as the Datadog SDK, and its memory didn't move: 333 MiB before, 331 MiB
after.

**Suggested fix:** apply the margin when the image adds a Java agent. When the same `dd-java-agent` switches to DDOT
mode, check current usage against the limit instead.

### F10: Node.js `http` + `fetch` pairs look like a duplicate

**Status:** observed · **Where:** verify-otel Step 5, duplicate client spans

**What happens:** after the switch, each outgoing frontend call has two `http.client.request` spans, one with
component `http` and one with `fetch`. Step 5 explains the `net` and `dns` children but not this pair. The baseline
already had it: 63 `http` and 63 `fetch` `http.request` spans with the Datadog SDK.

**Suggested fix:** add the pair to Step 5's Node.js note, and tell the agent to compare with the baseline's client
spans by component before calling a duplicate.

### F11: Trace lookup from a log usually finds nothing

**Status:** observed · **Where:** verify-otel Step 4, trace and log correlation

**What happens:** we took the first `trace_id` from an ads log and searched spans for it: nothing, because the trace
wasn't indexed. Starting from an indexed `servlet.request` span and searching logs for its trace ID worked at once,
and showed nginx → ads in one trace with its logs.

**Suggested fix:** lead with the span → logs direction, which the indexed span search makes reliable, and keep logs →
trace as the fallback.

### F12: Daemon collector can't find container IDs

**Status:** to investigate · **Where:** guide `values.yaml`, `collectors.daemon`

**What happens:** at startup the DDOT Collector 7.86.0 logs `Failed to identify cgroups version … open
/host/proc/mounts … APM data may be missing containerIDs`. The reference values don't mount `/host/proc`. We didn't
check whether spans lost container tags. Pod, deployment, and version tags were present.

**Suggested fix:** check whether `infraattributes` needs the mount, and either add it to the reference or document the
warning as harmless.

### F13: The audit extract hides fixes, such as the S-11 labels

**Status:** reproduced · **Where:** adapt-otel Step 2 (audit extract) and Step 3 (writing the changes)

Found by comparing this run with an earlier dry run of the same migration, cyrille-leclerc/storedog#2. Listed after
F12 because it was found later; its severity is Medium.

**What happens:** the Step 2 extract keeps only the Requirement, Recommendation, and Conflicts lines of each rule, and
drops the Fix bullets. The S-11 requirements only ask for the `resource.opentelemetry.io/*` annotations, built from the
existing `DD_SERVICE`, `DD_VERSION`, and `DD_ENV`. The step to add the `tags.datadoghq.com/*` labels and make the
`DD_*` variables read them is only in S-11's Fix.

The skill says to "load a whole rule only for its fix, in Step 3". The deployments were written from the S-08 example,
and S-11 was never loaded in full. So the labels were left out. Dry run #2, on an earlier skill revision, added them.

**Impact here:** low. The `DD_*` variables kept literal values that equal the annotations, and the Agent tags container
data from them too. But the labels weren't the single source of the service identity that the guide requires, so a
later `kubectl label` of the version could leave `DD_VERSION` and `service.version` apart.

**Fixed:**
- In the skill, agent-skills#253: Step 3 now says to load the whole rule of every `to apply` finding before writing
  its change, and names S-11 as the example.
- In this PR: the three DDOT deployments now carry the labels, and `DD_ENV`, `DD_SERVICE`, and `DD_VERSION` read them
  with the downward API. The rendered values are unchanged: `store-*`, `1.0.0`, `storedog-k8s`.

## Guide predictions that held

| Rule | Confirmed |
|---|---|
| S-13 | Java operation names unchanged: `servlet.request`, `spring.handler`, `postgresql.query` |
| S-13 | Python: `flask.request` → `http.server.request`, and `postgres.query` → `postgresql.query` with `ddtrace` 4.17.2 |
| S-13 | Next.js: `web.request` and `next.request` both become `http.server.request`, which counts each request twice (38 against 20 per bucket during the overlap) |
| S-13 | Traces stay connected across services still on the Datadog SDK with default propagation: nginx → ads, frontend → nginx → Ruby backend |
| S-13, S-02 | The Continuous Profiler keeps working through the Agent from all three DDOT pods |
| S-10 | Logs tailed by the Agent keep their trace IDs, with no OTLP copy; each line arrives once |
| S-11, C-03 | The `service.version` annotation fixed spans that reported the image tag `dev` instead of `1.0.0` |
| C-03, A-06 | The OTLP telemetry's host matched the Agent's (`lima-rancher-desktop`), so `datadog.host.name` wasn't needed |
| C-13 | The Operator gave the daemon collector Service `internalTrafficPolicy: Local` |
| C-14 | `storeCheckpoints: false` avoided the `volumes: null` rejection in chart 0.29.0 |

## What worked well

- The `[DECISION]` stops made a dry run easy to control: the inventory, the audit, and the change plan each came back
  for approval before anything was applied.
- "Render the unchanged repository first" caught the two local deviations on the cluster before any DDOT change, so
  the later diff was clean.
- The OTLP check from the app namespace before switching, and the canary-first rollout, gave a clear go/no-go.
- Filtering spans by `k8s.pod.name` told the old pod's Datadog-SDK spans apart from the new pod's DDOT spans during the
  overlap.
- The S-13 list of name changes was accurate enough to warn about dashboard and monitor changes before rollout.

The full verify results are in [`verify/verify-results.md`](verify/verify-results.md). Run on 2026-12-10.
