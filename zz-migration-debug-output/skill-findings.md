# Findings about the skill and the guide

The agent found no value on which the skill and the guide disagree, apart from the status of the DDOT Collector, which the skill already explains.

| # | Severity | Finding | Suggested fix | Status |
|---|---|---|---|---|
| F1 | Medium | The skill doesn't say what to do about the sampling of `service-proxy`, which stays on the Datadog SDK, when nobody can answer. The guide requires two variables there. Without them, the request counts of `ads` and `discounts` can be too low | Leave the proxy unchanged without agreement, and record the two variables to set | Fixed in datadog-labs/agent-skills#295 |
| F2 | Medium | The Compose file runs published images. The skill doesn't say that new images must be published before the change works | Name it as a step left for the user | Fixed in datadog-labs/agent-skills#295 |
| F3 | Medium | No way to see what reaches an OpenTelemetry Collector, and no rule for the level to report when only the export to Datadog fails | Temporary debug exporter, and a rule for the level | Fixed in datadog-labs/agent-skills#295 |
| F4 | Low | The verification starts the containers without building the images first | Build first | Fixed in datadog-labs/agent-skills#295 |
| F5 | Low | Two Docker Compose sections of the guide, and rules C-04, C-07, C-08, C-09 and C-11, aren't in the skill's loading table | Add them | Fixed in datadog-labs/agent-skills#295 |
| F6 | Low | The guide's log label for the DDOT Collector has no effect when `dd-agent` collects the logs | Use `com.datadoghq.ad.logs` in that case | Fixed in DataDog/opentelemetry-examples#632 |
| F7 | Low | Unclear whether the `opentelemetry-*` version pins of Python are needed when the OTLP logs are off | Say it in the guide | Open |
| F8 | Low | Unclear whether `ads` needs `datadog.log.source`, because the DDOT SDK for Java only exports OpenTelemetry Logs API records | Say it in the skill | Fixed in datadog-labs/agent-skills#295 |
| F9 | Low | S-13, S-07, S-10 and C-06 hold a lot of content for other platforms and languages: about 130 KB loaded in total | Split these rules in the guide | Open |

Not a defect: the DDOT Collector refuses an API key made only of digits without quotes. Only the placeholder key was like that.
