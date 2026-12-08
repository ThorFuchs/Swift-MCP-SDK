# TaskOwner value-contract correction

Status PREPARED_NOT_RUN / REVIEW_REQUIRED. RC1 S03-T06 and S09-T03.
Implements the value semantics review already recorded in the existing
[documentation checkpoint](https://github.com/ThorFuchs/Swift-MCP-SDK/blob/74cd9ab0857fa6ce81981d3b8c90718ba65c3b9d/Docs/Documentation/SPRINT6-REVIEW-CHECKPOINT.md).
No new public vulnerability report or runtime exposure claim.
Repository visibility is public; do not attach private security evidence,
exploit reproductions, credentials or sensitive store contents.

Base cd5ee57592d39f86972c7037f5c443206e9f256b; original TaskStore.swift blob 333c23dbe76474f177c0a077233a35a5b2462b28.
Keep TaskOwner's String fields, initializer, Codable layout and existing
Hashable API. Use canonical SDK ScalarText for equality and hash of
issuer, subject and resource. Three synthetic value contract cases.
The old source and historical documented observation remain immutable.
Native baseline/correction execution NOT_RUN. Independently validate
owner-scoped in-memory and SQLite store semantics (including reopen),
notification ownership, schema and public API/semantic compatibility
in private qualification. No SQLite migration, normalization, extension
scope expansion or dependency change. Full Tasks remains Wave 2;
existing mandatory identity isolation is not waived. Independent
owner/security review and exact final graph remain required.
