# Debug data of the dry run

> [!NOTE]
> **Debug data, not part of the change.** Nothing in the application reads this folder. It stays in the branch as a record of the dry run.

Dry run of 2027-01-01, 18:10 to 18:37 UTC, by a coding agent without anyone to answer its questions. It followed the `dd-instrument-otel` skill, which reads its facts from Datadog's guide.

## Setup

- Docker Compose on Rancher Desktop, arm64
- Skill: datadog-labs/agent-skills#295 at `1ae7cf3`
- Guide: `ADAPT-EXISTING-CONFIG.md` at `7ca038b` (DataDog/opentelemetry-examples#632)
- DDOT Collector 7.87.0, `dd-java-agent` 1.70.0, `ddtrace` 4.18.0
- Traffic: requests sent from inside the containers, for five routes of `ads` and the routes of `discounts`

## Folders

| Path | Content |
|---|---|
| `before/repo-rendered/`, `after/repo-rendered/` | The Compose files before and after the change, rendered with placeholder values. Secrets are redacted |
| `diff/` | The difference between the two |
| `sdk-startup/` | The configuration that each DDOT SDK logs at startup |
| `reference/` | The guide section that the DDOT Collector configuration comes from |
| `verify/verify-results.md` | The checks and their results |
| `verify/received-by-ddot-collector.txt` | Spans and metrics that the DDOT Collector received. The first column is a count. The service name is missing in this summary |
| `verify/temporary-*` | The test-only Compose override and debug exporter |
| `skill-findings.md` | What the dry run found about the skill and the guide |

## Local deviations

- **No Datadog API key.** The run used a placeholder, so Datadog answered 403. Nothing was checked in Datadog.
- Only `ads`, `discounts`, `postgres`, `dd-agent` and `ddot-collector` ran, without `service-proxy`, and without host ports.
- `ads`, `discounts` and `postgres` were built locally.
- The DDOT Collector configuration was copied into a test image, because Rancher Desktop doesn't share the work folder.
- No baseline was captured in Datadog or from running containers: `before/` only has the rendered files.
