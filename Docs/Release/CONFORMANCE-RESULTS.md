# Official MCP conformance — development evidence

**Disposition: ACCEPT_REQUIRED_PROTOCOL_CONFORMANCE_2026_07_28 (scoped).** The [independent Control Tower decision](https://github.com/ThorFuchs/Swift-MCP-SDK/pull/20#pullrequestreview-6214170338) accepts the 69 required server/client wire-role scenarios in Debug and Release on the exact tested development source and host below. The non-scored Tasks status-notification case remains `UPSTREAM_NOT_SCORABLE / NOT_ADMITTED`; the six optional client-authorization extension failures remain `OPTIONAL_EXTENSION_NOT_ADMITTED`. Neither is a required failure or an accepted optional capability. Product, platform, dependency, API-freeze, main and RC1 release admission remain separate.

The two complete runs use the same clean source commit `c942c5cf61b39637dde8f78947ef2756ec15190a`, tree `50162cf41614feca89e081135c7bdf97d26e5a9e`. The SDK was built on arm64 macOS 27.3 (26C5035r), Xcode 27.2 (27B48), Apple Swift 6.4.2 and Node 26.14.0. The host had 32 GiB RAM and 10 CPUs; the Debug run started with approximately 13.4 GiB free. The Debug and Release runs are separate; an executable declaring macOS 15 does not prove execution on macOS 15.

| Identity | Value |
|---|---|
| Official upstream | `f44482ba17df816d3176962a11cdf36aec9bda00`, tree `b889cc09cd0eb93197e27eef49a28c5a73507d9d` |
| npm referee | `@modelcontextprotocol/conformance@0.2.0-alpha.12`; installed CLI SHA-256 `b56fb575e61edaac83c2008af40a6a78b47815c4038a02a9b04cd336d38832a0` |
| npm lock | SHA-256 `a0ad16502c391fcb156a844311a0c67d5ad13ecf86f637eaba172c6a0e99eb19` |
| Installed referee package manifest | SHA-256 `4ae4ff57332d4cc1ed631b70e57d549b8c529dbf22f75b234e446bc6a2811bde` |
| Debug fixture binaries (server / client) | SHA-256 `8cb3b857d43bbef29fb6a4fad9cd0e94c28465db0585103a15f850faaa2b5a91` / `be1715864589e93a7f58957b462c280f4176c8827a68770652842052607c4b96` |
| Release fixture binaries (server / client) | SHA-256 `bc0b1c167b0a5cfbe8f128dd58d8b5543107c494cf53680b61f23af385c93d57` / `885fcfb2c8536ea67e72e63a224ddcbb1852395f68d4386a9beba63d2e57aa64` |
| Frozen requirements | Git blob `b0c4f8560429e8f4b6c89833cc0b35405bc004ff`; SHA-256 `ae2f4f6210fd729e2e318edd5bbfa31a43cee0bc608e48052fa26dbf1d939b57`; byte-identical to installed referee and pinned upstream |
| Root / fixture lock | SHA-256 `2fbd79899776f0a214fcd83907dfd65a5eea92da1ee8fad2f41f55fbc7eb6e16` / `d6e147e44e768e23e2e233ee1dcd3516007b2404b3c6b7d229c29d2f03b773ad`; 27 shared states identical, both checkout sets verified |
| Debug graphs | Root `573b6bb58d1e87eef505fb7dac476764c4d755687666d3a87e1d91c6664afda5`; fixture `2be5f26a7c40fed1799287ef7ee1b0d72e5c1dc9bc9a1f4e07f2c19ef95f4b4e` (SHA-256) |
| Release graphs | Root `573b6bb58d1e87eef505fb7dac476764c4d755687666d3a87e1d91c6664afda5`; fixture `2be5f26a7c40fed1799287ef7ee1b0d72e5c1dc9bc9a1f4e07f2c19ef95f4b4e` (SHA-256) |
| Debug raw evidence | Private archive SHA-256 `0baf2af42ca240fcd5cb2feeb3d7a10f074c3d84aa3f9a5e4a05fd12ac503899` |
| Release raw evidence | Private archive SHA-256 `a4465ba081b91f83e729b97430aeb40773b76cfd0f3dd0fe44e8060794ab2888` |

The canonical invocation was `Scripts/conformance.sh all debug` and separately `Scripts/conformance.sh all release`. The official `--requirements 2026-07-28` selector and scoring were used for each role; seven Skills diagnostics were invoked separately. No expected-failures baseline was used. Full exact command arrays, timestamps, exit codes, dependency graph JSON, per-scenario checks and private fixture/client logs are in each archive. The first debug attempt, including the original reporting defect and its own raw data, remains separately archived with SHA-256 `90b71709913946e12710a5022f1495a379ef3d3106215c8319578bac3ebe4056`.

The later [HTTP shutdown candidate](../Migration/FirstIntegration/HTTP-SHUTDOWN-CANDIDATE.md) changes production lifecycle code. The required-conformance acceptance below remains tied to its original execution source. The [complete Debug/Release evidence](../Migration/FirstIntegration/SHUTDOWN-CONFORMANCE-RESULTS.md) at execution commit `4ad459193a23c49481c3b59f0f734ea915041191`, tree `580a0fedbd6eff92363a5ee6ccf98fd5e9e3b737`, received its own [scoped required-conformance acceptance](https://github.com/ThorFuchs/Swift-MCP-SDK/issues/23#issuecomment-7477333064). Its original runner retains HOLD for the upstream-skipped optional Tasks diagnostic; HTTP shutdown admission remains separately on HOLD.

## Required scenarios

A `WARNING` records a non-failing referee warning or skipped subcheck, not a silent failure. The client header scenario has legacy initialize-related subchecks skipped for this stateless protocol revision; the server stateless scenario reports a SHOULD notification warning.

| Role | Scenario | Debug | Release | Checks D / R |
|---|---|---|---|---|
| server | `server-stateless` | WARNING | SUCCESS | 30 / 30 |
| server | `completion-complete` | SUCCESS | SUCCESS | 2 / 2 |
| server | `tools-list` | SUCCESS | SUCCESS | 4 / 4 |
| server | `tools-call-simple-text` | SUCCESS | SUCCESS | 2 / 2 |
| server | `tools-call-image` | SUCCESS | SUCCESS | 2 / 2 |
| server | `tools-call-audio` | SUCCESS | SUCCESS | 2 / 2 |
| server | `tools-call-embedded-resource` | SUCCESS | SUCCESS | 2 / 2 |
| server | `tools-call-mixed-content` | SUCCESS | SUCCESS | 2 / 2 |
| server | `tools-call-error` | SUCCESS | SUCCESS | 2 / 2 |
| server | `tools-call-with-progress` | SUCCESS | SUCCESS | 2 / 2 |
| server | `server-sse-multiple-streams` | SUCCESS | SUCCESS | 2 / 2 |
| server | `resources-list` | SUCCESS | SUCCESS | 2 / 2 |
| server | `resources-read-text` | SUCCESS | SUCCESS | 2 / 2 |
| server | `resources-read-binary` | SUCCESS | SUCCESS | 2 / 2 |
| server | `resources-templates-read` | SUCCESS | SUCCESS | 2 / 2 |
| server | `sep-2164-resource-not-found` | SUCCESS | SUCCESS | 4 / 4 |
| server | `prompts-list` | SUCCESS | SUCCESS | 2 / 2 |
| server | `prompts-get-simple` | SUCCESS | SUCCESS | 2 / 2 |
| server | `prompts-get-with-args` | SUCCESS | SUCCESS | 2 / 2 |
| server | `prompts-get-embedded-resource` | SUCCESS | SUCCESS | 2 / 2 |
| server | `prompts-get-with-image` | SUCCESS | SUCCESS | 2 / 2 |
| server | `dns-rebinding-protection` | SUCCESS | SUCCESS | 2 / 2 |
| server | `caching` | SUCCESS | SUCCESS | 8 / 8 |
| server | `input-required-result-basic-elicitation` | SUCCESS | SUCCESS | 3 / 3 |
| server | `input-required-result-basic-sampling` | SUCCESS | SUCCESS | 3 / 3 |
| server | `input-required-result-basic-list-roots` | SUCCESS | SUCCESS | 3 / 3 |
| server | `input-required-result-request-state` | SUCCESS | SUCCESS | 3 / 3 |
| server | `input-required-result-multiple-input-requests` | SUCCESS | SUCCESS | 3 / 3 |
| server | `input-required-result-multi-round` | SUCCESS | SUCCESS | 4 / 4 |
| server | `input-required-result-missing-input-response` | SUCCESS | SUCCESS | 2 / 2 |
| server | `input-required-result-non-tool-request` | SUCCESS | SUCCESS | 3 / 3 |
| server | `input-required-result-result-type` | SUCCESS | SUCCESS | 2 / 2 |
| server | `input-required-result-unsupported-methods` | SUCCESS | SUCCESS | 2 / 2 |
| server | `input-required-result-tampered-state` | SUCCESS | SUCCESS | 2 / 2 |
| server | `input-required-result-capability-check` | SUCCESS | SUCCESS | 2 / 2 |
| server | `input-required-result-ignore-extra-params` | SUCCESS | SUCCESS | 2 / 2 |
| server | `input-required-result-validate-input` | SUCCESS | SUCCESS | 3 / 3 |
| client | `tools_call` | SUCCESS | SUCCESS | 2 / 2 |
| client | `request-metadata` | SUCCESS | SUCCESS | 8 / 8 |
| client | `auth/metadata-default` | SUCCESS | SUCCESS | 33 / 33 |
| client | `auth/metadata-var1` | SUCCESS | SUCCESS | 35 / 35 |
| client | `auth/metadata-var2` | SUCCESS | SUCCESS | 35 / 35 |
| client | `auth/metadata-var3` | SUCCESS | SUCCESS | 37 / 37 |
| client | `auth/basic-cimd` | SUCCESS | SUCCESS | 25 / 25 |
| client | `auth/scope-from-www-authenticate` | SUCCESS | SUCCESS | 29 / 29 |
| client | `auth/scope-from-scopes-supported` | SUCCESS | SUCCESS | 29 / 29 |
| client | `auth/scope-omitted-when-undefined` | SUCCESS | SUCCESS | 29 / 29 |
| client | `auth/scope-step-up` | SUCCESS | SUCCESS | 50 / 50 |
| client | `auth/scope-retry-limit` | SUCCESS | SUCCESS | 26 / 26 |
| client | `auth/token-endpoint-auth-basic` | SUCCESS | SUCCESS | 34 / 34 |
| client | `auth/token-endpoint-auth-post` | SUCCESS | SUCCESS | 34 / 34 |
| client | `auth/token-endpoint-auth-none` | SUCCESS | SUCCESS | 34 / 34 |
| client | `auth/pre-registration` | SUCCESS | SUCCESS | 25 / 25 |
| client | `auth/resource-mismatch` | SUCCESS | SUCCESS | 6 / 6 |
| client | `auth/offline-access-scope` | SUCCESS | SUCCESS | 26 / 26 |
| client | `auth/offline-access-not-supported` | SUCCESS | SUCCESS | 29 / 29 |
| client | `auth/authorization-server-migration` | SUCCESS | SUCCESS | 54 / 54 |
| client | `auth/iss-supported` | SUCCESS | SUCCESS | 29 / 29 |
| client | `auth/iss-not-advertised` | SUCCESS | SUCCESS | 29 / 29 |
| client | `auth/iss-supported-missing` | SUCCESS | SUCCESS | 18 / 18 |
| client | `auth/iss-wrong-issuer` | SUCCESS | SUCCESS | 18 / 18 |
| client | `auth/iss-unexpected` | SUCCESS | SUCCESS | 18 / 18 |
| client | `auth/iss-normalized` | SUCCESS | SUCCESS | 18 / 18 |
| client | `auth/metadata-issuer-mismatch` | SUCCESS | SUCCESS | 9 / 9 |
| client | `sep-2322-client-request-state` | SUCCESS | SUCCESS | 5 / 5 |
| client | `http-standard-headers` | WARNING (2 skipped checks) | WARNING (2 skipped checks) | 11 / 11 |
| client | `http-custom-headers` | SUCCESS | SUCCESS | 18 / 18 |
| client | `http-invalid-tool-headers` | SUCCESS | SUCCESS | 12 / 12 |
| client | `json-schema-ref-no-deref` | SUCCESS | SUCCESS | 1 / 1 |

## Official non-scored diagnostics

The `extension`, `pending`, and `added-after-release` classifications come directly from the frozen requirements. FAIL and SKIPPED outcomes remain visible and do not enter the 69 required count.

| Role | Scenario | Reason | Debug | Release |
|---|---|---|---|---|
| server | `tasks-lifecycle` | extension | SUCCESS | SUCCESS |
| server | `tasks-capability-negotiation` | extension | SUCCESS | SUCCESS |
| server | `tasks-wire-fields` | extension | SUCCESS | SUCCESS |
| server | `tasks-request-state-removal` | extension | SUCCESS | SUCCESS |
| server | `tasks-mrtr-input` | extension | SUCCESS | SUCCESS |
| server | `tasks-request-headers` | extension | SUCCESS | SUCCESS |
| server | `tasks-dispatch-and-envelope` | extension | SUCCESS | SUCCESS |
| server | `tasks-status-notifications` | extension | SKIPPED (1 skipped checks) | SKIPPED (1 skipped checks) |
| server | `tasks-required-task-error` | extension | SUCCESS | SUCCESS |
| server | `tasks-mrtr-composition` | extension | SUCCESS | SUCCESS |
| server | `json-schema-2020-12` | pending | SUCCESS | SUCCESS |
| server | `http-header-validation` | pending | SUCCESS | SUCCESS |
| server | `http-custom-header-server-validation` | pending | SUCCESS | SUCCESS |
| client | `auth/client-credentials-jwt` | extension | FAILURE | FAILURE |
| client | `auth/client-credentials-basic` | extension | FAILURE | FAILURE |
| client | `auth/enterprise-managed-authorization` | extension | FAILURE | FAILURE |
| client | `auth/dpop` | extension | FAILURE | FAILURE |
| client | `auth/dpop-nonce` | extension | FAILURE | FAILURE |
| client | `auth/wif-jwt-bearer` | extension | FAILURE | FAILURE |
| client | `json-schema-2020-12-preservation` | added-after-release | SUCCESS | SUCCESS |

## Additional Skills diagnostics

| Role | Scenario | Debug | Release |
|---|---|---|---|
| server | `sep-2640-skills-enumeration` | SUCCESS | SUCCESS |
| server | `sep-2640-skills-manifest` | SUCCESS | SUCCESS |
| server | `sep-2640-skills-directory` | SUCCESS | SUCCESS |
| client | `sep-2640-client-no-prefetch` | SUCCESS | SUCCESS |
| client | `sep-2640-client-verify-digest` | SUCCESS | SUCCESS |
| client | `sep-2640-client-verify-size` | SUCCESS | SUCCESS |
| client | `sep-2640-client-verify-frontmatter` | SUCCESS | SUCCESS |

## Wire validation and ownership

Each run reported 46 successful server and two successful client `wire-schema-valid` checks, with no `wire-schema-harness-error`. Such an error is a harness issue, not automatically an SDK defect.

In each configuration, both server fixture instances exited successfully after joining both owned services and satisfying their zero-activity guards.

The pinned upstream referee explicitly skips the Tasks notification case pending its subscriptions/listen rewrite: `UPSTREAM_NOT_SCORABLE / NOT_ADMITTED`, neither an SDK failure nor a pass. Separate [native Tasks stream witnesses](../Migration/FirstIntegration/TASK-NOTIFICATIONS-QUALIFICATION.md) passed for production in-process and HTTP/HTTPS loopback/SSE transports, including distinct principals through a test verifier, and remain subject to Control Tower review. The ten official Tasks diagnostics comprise nine successes and one upstream skip; the native witnesses do not turn that skip into a pass. Six non-scored client authorization extension scenarios remain `OPTIONAL_EXTENSION_NOT_ADMITTED`; their individual causes are recorded in the [historical OAuth triage](../Migration/FirstIntegration/OPTIONAL-OAUTH-TRIAGE.md). [Issue #23](https://github.com/ThorFuchs/Swift-MCP-SDK/issues/23) defers A6 beyond RC1. No frozen requirement or referee implementation was modified. Actual macOS 15 runtime, iOS device runtime, Linux, STDIO and MCPInProcess platform/runtime qualification, physical writer suspension, product-specific Tasks and optional OAuth, a versioned external consumer, dependency/security/license admission, API freeze, main merge and RC1 release remain open.

The setup evidence, including the initial client fixture compilation failure, corrected build, version-mismatch negative control and both smokes, is retained separately with SHA-256 `866664c43c5af35428ba23662678cb9c63585e646b698cf599b83567c036e4e0`. The checkout audit of all 27 root and fixture revisions has SHA-256 `40f5fc0ba781d17392f2e68cb1fe0885afa6e1d5f04312b23fd45d7a19834283`. Earlier corrected Debug and Release runs at `33235d4ba592cc72c7de13f7ce3a661fe68eab85` remain separately archived with SHA-256 `ec655747e23079a39cbd7bcc39e85b996c09b7e6004c0c4f473780c9ca6dc96b` and `db178113828a6c1e46adf29c0514b8e452a8285c02841334af123060f9834b20`, respectively.

Final Debug run: `2026-12-07T00:03:55.150Z`–`2026-12-07T00:06:39.136Z`; final Release run: `2026-12-07T00:06:59.169Z`–`2026-12-07T00:09:19.082Z`. Times are UTC.
