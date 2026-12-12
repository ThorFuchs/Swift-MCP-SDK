# Shutdown candidate — complete conformance evidence

**Disposition: `ACCEPT_REQUIRED_PROTOCOL_CONFORMANCE_2026_07_28_SCOPED`.** The [Control Tower decision](https://github.com/ThorFuchs/Swift-MCP-SDK/issues/23#issuecomment-7477333064) accepts the 69 required wire-role scenarios in Debug and Release only for the exact execution commit, tree and development host below. HTTP shutdown and all product, platform and release admissions remain separate and held or pending as applicable. The official Tasks scenario remains `UPSTREAM_NOT_SCORABLE / NOT_ADMITTED` and the six optional OAuth extensions remain `OPTIONAL_EXTENSION_NOT_ADMITTED`; A6 is deferred beyond RC1 by [Issue #23](https://github.com/ThorFuchs/Swift-MCP-SDK/issues/23). The [machine-readable matrix](SHUTDOWN-CONFORMANCE-RESULTS.json) enumerates all 89 official scenarios and seven separate Skills diagnostics per configuration, including check IDs, warning/skip/failure statuses and wire-schema outcomes. It contains no raw OAuth context or credentials. Its `REVIEW_REQUIRED` and per-profile `NOT_ASSESSED` admission fields are preserved as the original pre-decision execution receipt; the later Control Tower disposition is recorded here and in Issue #23.

## Exact identity and execution

| Identity | Value |
|---|---|
| Clean execution commit / tree | `4ad459193a23c49481c3b59f0f734ea915041191` / `580a0fedbd6eff92363a5ee6ccf98fd5e9e3b737` |
| Production candidate / tree | `dd347169bd96f38efc52521bd45704148d4d8bfd` / `87e60090b8e9864ac5ff59ffbb410b8bc14ee933`; later commits before execution changed documentation only |
| Frozen requirements | `2026-07-28`, Git blob `b0c4f8560429e8f4b6c89833cc0b35405bc004ff`, SHA-256 `ae2f4f6210fd729e2e318edd5bbfa31a43cee0bc608e48052fa26dbf1d939b57`, identical to installed referee |
| Referee | `@modelcontextprotocol/conformance@0.2.0-alpha.12`, upstream commit `f44482ba17df816d3176962a11cdf36aec9bda00`; installed CLI SHA-256 `b56fb575e61edaac83c2008af40a6a78b47815c4038a02a9b04cd336d38832a0` |
| Referee npm lock / package manifest | SHA-256 `a0ad16502c391fcb156a844311a0c67d5ad13ecf86f637eaba172c6a0e99eb19` / `4ae4ff57332d4cc1ed631b70e57d549b8c529dbf22f75b234e446bc6a2811bde` |
| Root / fixture lock | SHA-256 `2fbd79899776f0a214fcd83907dfd65a5eea92da1ee8fad2f41f55fbc7eb6e16` / `d6e147e44e768e23e2e233ee1dcd3516007b2404b3c6b7d229c29d2f03b773ad`; 27/27 checkouts match in each workspace |
| Debug fixture server / client binaries | SHA-256 `3c330a05c7f86a1c6c1761b86a523573570ffc0fdd9309f611bd12b0593b5e09` / `be1715864589e93a7f58957b462c280f4176c8827a68770652842052607c4b96` |
| Release fixture server / client binaries | SHA-256 `028d6bc58cfdd603981a7f46e3f2b5811e4b1a14ea9b43b565fd374d770d21b0` / `885fcfb2c8536ea67e72e63a224ddcbb1852395f68d4386a9beba63d2e57aa64` |
| Debug root / fixture graph | SHA-256 `573b6bb58d1e87eef505fb7dac476764c4d755687666d3a87e1d91c6664afda5` / `ebd437cd2cb6b2bdbdcf27d2dec7e0df8cfbbee88a42b11d03b2224cd5fe0df1` |
| Release root / fixture graph | SHA-256 `ceedc0436e1a763fbc8f147ec176d535c6f112f95c492dd89557d6b10711aac8` / `ebd437cd2cb6b2bdbdcf27d2dec7e0df8cfbbee88a42b11d03b2224cd5fe0df1`; root bytes differ only in ordering of two Hummingbird traits, and graphs match when trait sets are normalized |

The host was arm64 macOS 27.3 (26C5035r), Apple Swift 6.4.2 and Node 26.14.0. Debug ran 2026-12-07 06:39:07–06:41:36 UTC; Release ran 06:42:03–06:44:31 UTC, sequentially. The commands were:

```sh
Scripts/conformance.sh all debug
Scripts/conformance.sh all release
```

Each original runner reported **1 / HOLD** (the archived wrapper does not independently persist the outer exit code), solely because the upstream non-scored Tasks status-notification scenario is skipped and the runner intentionally retains incomplete diagnostic evidence as HOLD. All 11 recorded build/referee/diagnostic subprocesses in each run exited 0; there was no harness error. No expected-failures baseline, suite patch or requirements modification was used. A 4-GiB disk guard monitored both runs.

## Scenario disposition

| Scope | Debug | Release |
|---|---|---|
| Required server, 37 | 36 SUCCESS, 1 WARNING, 0 failures | 37 SUCCESS, 0 failures |
| Required client, 32 | 31 SUCCESS, 1 WARNING, 0 failures | 31 SUCCESS, 1 WARNING, 0 failures |
| Official non-scored, 20 | 13 SUCCESS, 6 FAILURE, 1 SKIPPED | 13 SUCCESS, 6 FAILURE, 1 SKIPPED |
| Additional Skills diagnostics, 7 | 7 SUCCESS | 7 SUCCESS |
| Wire-schema checks | server 46 SUCCESS; client 2 SUCCESS | server 46 SUCCESS; client 2 SUCCESS |

The Debug `server-stateless` SHOULD warning remains `sep-2575-server-sends-prompts-list-changed-on-subscription`. The client `http-standard-headers` warning retains two skipped legacy `sep-2243-client-includes-standard-headers` subchecks in both runs. The same six optional OAuth cases fail in both: `auth/client-credentials-jwt`, `auth/client-credentials-basic`, `auth/enterprise-managed-authorization`, `auth/dpop`, `auth/dpop-nonce`, and `auth/wif-jwt-bearer`. The referee itself skips `tasks-status-notifications` because its pinned implementation observes the wrong channel. All 89 official scenario statuses in each configuration match the prior independently accepted execution's corresponding configuration; the scoped acceptance does not rewrite warnings/skips as passes.

Both server fixtures in each run exited 0 after joining their two services and reporting zero activity. None of their four logs contains the orderly-listener `Waiting on child channel: CancellationError()` message. This does not erase the separately retained parent-task cancellation logs from the focused test packet.

A separate validation compared every scenario against the frozen requirements, recomputed each status from its raw `checks.json`, checked the seven additional Skills results, checked all 11 subprocess exits and both fixture shutdowns per run, and compared the scenario classifications with the prior recorded Debug and Release results. The existing result-parser tests passed 3/3. The audit did not publish or reinterpret private OAuth data.

## Private evidence and review boundary

| Profile | Private archive | Bytes | SHA-256 |
|---|---|---:|---|
| Debug | `shutdown-conformance-full-debug-4ad4591.tar.gz` | 100,131 | `4182051a38cf70fb83a9e59e76df1b958b8f16d3e9549451bcdf97cb5e2e42a1` |
| Release | `shutdown-conformance-full-release-4ad4591.tar.gz` | 99,651 | `f635b9da7826bc976c00ef53849ac4c5a036864394c4044c6f9f68578154369e` |

These archives preserve all result files, manifests, referee logs and synthetic OAuth context locally; only the sanitized matrix is committed. Prior source acceptance remains untouched in [the historical report](../../Release/CONFORMANCE-RESULTS.md). The Control Tower has accepted only the exact required-conformance scope; admission of the RED/GREEN [shutdown candidate](HTTP-SHUTDOWN-CANDIDATE.md) remains on HOLD. Actual minimum-OS/device and Linux runtime, physical writer suspension, full optional Tasks/OAuth admission, dependency/security/license, API freeze, main merge and RC1 release remain separate.
