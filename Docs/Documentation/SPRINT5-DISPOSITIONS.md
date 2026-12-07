# Sprint 5 scoped documentation decisions

The maintainer explicitly ratified the following proposed scope in this Codex chat on 2026-12-07:

- D00: `ACCEPT_SCOPED_BASELINE` for the reviewed, pinned 2,559-entry baseline.
- The four D00 classification corrections: `RATIFY` as the working overlay; the historical matrix and source ledger remain unchanged.
- D01 compiler and multi-module archive: `ACCEPT_SCOPED` for the recorded evidence.
- D01 local hosting candidate: `ACCEPT_FUNCTIONAL_SCOPE` for the recorded local scenarios, not a publication decision.
- D02-A0 pilot: `ACCEPT_SCOPED`; D02-A1/A2: `AUTHORIZE_CONTENT_WORK`.
- Renderer security and public publication remain `HOLD`.

These decisions are limited to documentation, the stated source/evidence identities and tested scope. They do not establish API freeze, platform or security admission, source-drift equivalence, or release approval. The prior 5/777/1769/8 matrix and the individual overlays remain historical evidence; the combined working starting counts are 10/774/1766/9.

The SQLite `maximumPayloadBytes` static overflow observation was communicated separately to the Wave 1 qualification owner as [Issue #23 comment 7485932456](https://github.com/ThorFuchs/Swift-MCP-SDK/issues/23#issuecomment-7485932456); it remains an unexecuted static observation for owner triage, not a confirmed runtime defect.
