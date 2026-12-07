# D00 classification decision packet

Status: REVIEW_REQUIRED. Historical coverage remains unchanged. Four independent-review proposals are pending owner disposition; the RequestID contract was separately ratified for the D02 pilot.

| Symbol (precise identifier) | Historical | Proposed | Source evidence and reason |
|---|---|---|---|
| `MCPHTTPClient` · `s:13MCPHTTPClient19HTTPClientTransportV` | partial | contradictory | `Sources/MCPHTTPClient/HTTPClientTransport.swift:45`: A logical exchange may make subsequent POSTs for 401 and 403 challenges. |
| `MCPHTTPClient` · `s:13MCPHTTPClient21HTTPClientAuthorizingP15handleChallengeySbAA017HTTPAuthorizationE0VYaKF` | documented | partial | `Sources/MCPHTTPClient/HTTPClientTransport.swift:67`: False is an ordinary no-retry outcome. |
| `MCPHTTPClient` · `s:13MCPHTTPClient26HTTPAuthorizationChallengeV17sentAuthorizationSSSgvp` | partial | contradictory | `Sources/MCPHTTPClient/HTTPClientTransport.swift:54`: An Authorization value from headers() can be sent without being captured here. |
| `MCPInProcess` · `s:9MCPClient15ClientTransportPAAE21mirrorsToolParametersSbvp::SYNTHESIZED::s:12MCPInProcess02InB7SessionC` | documented | partial | `Sources/MCPClient/ClientTransport.swift:33`: The inherited summary does not explicitly state the default false value; presentation remains unverified. |

Historical counts: 5 documented / 777 partial / 1,769 missing / 8 contradictory = 2,559. Proposed overlay: 3 / 777 / 1,769 / 10 = 2,559. The matrix and ledger remain scoped to SDK commit `bc6c466071b39dcaac882942649c2581d29aacba`.

The 2,275 SDK source-review records and 284 framework-origin records are separate categories in the historical ledger. Of the 284 framework-origin entries, 137 had an inherited placeholder in the four-module proof and 147 remain `NOT_ASSESSED` for presentation. Exceptions require a reviewer to establish no additional SDK-specific semantics; none is silently admitted.

The original exact review packet was transferred to the existing private repository, branch `docs/docc-developer-portal`, commit `d402749c38c93a4c5582fb3fa7dcbabaa8a6e3af`; no PR or public publication was created.
