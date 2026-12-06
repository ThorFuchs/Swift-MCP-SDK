# S03-T01 Core teardown source preflight

**Disposition** `PREPARED_NOT_RUN`. This read-only preflight identifies the exact native witnesses and their dependencies. Owner authorization and a reserved physical runner remain prerequisites for execution. [Core issue #29](https://github.com/ThorFuchs/Swift-MCP-Server/issues/29)

| Role | Commit | Tree |
|---|---|---|
| Core main and A2.2b.2 integrated foundation | `1b44c3c91d9f1ce128401e3ba2679555c11ab700` | `0e48f0d522a45115f7acfa6b38c45d0742ffa082` |
| Real server teardown slice 1 | `f40d373efcab14a10b139d84afe080cba208d582` | `59326aacd57dd3cc47492c4940184db9e0902c50` |
| Abrupt teardown slice 2 | `aaeb70b8534501dd08a7e5ebac716cb9e6965a74` | `afc395d4974735cdf49faf738570be8599556094` |
| Historical A2.2b.3b GREEN2 | `768f2511ba2248837c02867c1e931a95ea2989fb` | `c7432a472f210e9168a121c515a180328db42b9e` |

Live branch observations identify `f40d373e` on `test/core29-a22b3c-real-server-teardown` and `aaeb70b8` on `qualification/core29-a22b3d-combined-aaeb70b`. Both descend from the listed Core main. The second commit has the first as its sole parent. Its two-path delta adds `StdioAbruptTeardownTests.swift` (blob `6e65627a509c672a0f766b6ee63467047c152d0f`) and changes the fixture blob from `62cc1a3a51e1fad468a367adb2b1b85ef72ceda3` to `903070fd3d4ed322424f0f5a9d592219e6dc1a0c`. Production files have no second-slice delta. Refresh both branches and current main before any execution or adoption. [Slice 1 contract](https://github.com/ThorFuchs/Swift-MCP-Server/blob/f40d373efcab14a10b139d84afe080cba208d582/Docs/Release/CORE_29_A22B3C_REAL_TEARDOWN.md) · [Slice 2 source](https://github.com/ThorFuchs/Swift-MCP-Server/blob/aaeb70b8534501dd08a7e5ebac716cb9e6965a74/Tests/MCPClientStdioLifecycleTests/StdioAbruptTeardownTests.swift)

## Existing evidence and gaps

The A2.2b.2 post-merge and A2.2b.3b GREEN2 receipts qualify their named historical source scopes. The slice 1 contract documents a replayed tree identity for the B3b qualified source. It also explicitly records its three added real-server tests as native `NOT_RUN`. The available slice 2 test commit contains no accompanying native acceptance receipt. Do not transfer a prior native result to either new commit/tree.

| Slice | Exact public-path witness | Required observed result |
|---|---|---|
| 1 | `realProviderCancellationExitsWhileChannelRemainsOpen` | Real fixture READY, observed provider entry, cancellation and exit, independent echo recovery and final joined zero-state receipt. |
| 1 | `clientListenCancellationReleasesHubBeforeProcessShutdown` | ACK and live subscription, cancellation/join, live zero-subscription observation before process shutdown, echo recovery and final clean receipt. |
| 1 | `realServerEOFClosesListenWithExactCancellationAndTerminal` | Actual ACK, controlled stdin close, ordered cancellation and terminal callbacks with exact correlation, fixture join and final zero counters. |
| 2 | `abnormalExitFailsActiveProviderAndListenWithoutGracefulTerminal` | Controlled exit 47 while provider and listen are active, expected typed exchange/run errors, joined child and no fabricated graceful terminal. |
| 2 | `receiverFailureReleasesRealSubscriptionAndRecovers` | Receiver error preserved, live subscription released, echo recovery and normal joined shutdown. |
| 2 | `hostRunCancellationJoinsChildAndEndsIndependentExchange` | Cancel the run owner, observe cancellation and independent exchange outcome, then confirm joined child and stopped transport. |
| 2 | `sameTransportReusesRetiredExactIdentityOnlyAfterAbnormalRunJoins` | Original ID/token remain busy while run is live, run joins after abnormal exit, then the same transport admits them on a new run with exact progress/terminal receipts. |

The tests use real fixture provider/subscription observations. A killed process cannot execute a graceful provider defer. The owned-PID `ESRCH` check supplements the join evidence. These sources do not establish an FD-leak or allocator bound. Fixture instrumenting and stub typechecking are preparation evidence.

## Native qualification boundary

Slice 1's pinned contract specifies 36 named focused executions in each configuration and 397 full Debug executions, for 469 cumulative planned executions, along with raw logs, actual command and tee exits, fixture hashes and before/after source/dependency receipts. The slice 2 source adds four functions and changes a fixture. Its combined named-test inventory, fixture build identities, assertion/marker receipt policy and full regression count require an explicit owner-reviewed packet on the exact selected tree. Do not infer native GREEN from test count or reuse a launcher pinned to the prior candidate. Preserve both candidates and the original RED/HOLD records.

A qualifying operator packet must identify actual Apple Swift/Xcode/OS/architecture, selected host and free storage, exact checkout commit/tree, root and fixture dependency graph and clean-source checks, each independently logged command and tee exit, named receipts and real fixture completion, plus private archive name, byte count and SHA-256. Serialize the physical Studio lane. Handoff prior failures and separately resolve A2.2b.4 bounds, the A2.2b.5 HTTP client counterpart, current-base combined proof, normal/optimized CI and final owner admission.
