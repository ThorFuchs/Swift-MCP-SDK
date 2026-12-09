# IC02/D4 — exact extension identities and core filter ownership

**PREPARED_NOT_RUN / REVIEW_REQUIRED**. S03-T06; source base IC02-D2 `db44f5b226aa54a7b961bfeb430baaaa60c20e14`; test-first `2631033c9347c8d8d5fb64867ef0a80c530ba546`. Native RED/GREEN NOT_RUN.

Three narrowly scoped corrections on existing owner paths:

- The four typed Core subscription members have one input authority. Reserved keys supplied via SubscriptionFilter.extensions now throw the existing JSONFailure(.configuration, code: .invalidOperation) before an exchange, even when the typed field is false or empty. Unknown extension payloads remain raw, and no new extension grammar is inferred. This is a proposed local configuration contract, not a new protocol requirement.
- A raw input request can invoke only the exact registered method spelling. The existing String-keyed host dictionary is retained; lookup verifies the stored key's UTF-8 bytes before invoking the callback. A canonically equivalent foreign spelling is unsupportedInput. This does not claim that public String dictionaries can represent two canonically equivalent host keys.
- TasksClient.wait deduplicates answered InputRequests by their already-admitted JSONKey identity. Distinct scalar keys across polls receive distinct answers, while exact repeats are suppressed. No change to task input round, wait lifetime, polling, error or result contracts. Aggregate task-wait state is a separate work obligation.

Four appended test functions: all four reserved filter keys with typed fields both omitted and enabled (eight local-refusal cases, zero exchanges); unrelated raw extension positive control; canonically equivalent raw-method negative and exact positive; distinct task input keys across polls and exact-repeat deduplication. No existing test bytes removed or assertions weakened. No public type/signature, manifest, dependency or frozen-reference change.

Open D4 contract decisions: resource-update sub-resource policy versus existing exact acknowledged URI admission; Skills entry originating-authority/lifetime policy; public String-keyed representation boundaries; no invented URI normalization or generic extension membership policy. D5 effective authorization lifetime, D6, aggregate I/O, native qualification and RC1 gates remain open. No merge, workflow dispatch or release action.
