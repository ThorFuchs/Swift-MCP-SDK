# U00 — Preservation and provenance

Status: INVENTORY_CAPTURED; FULL_PRESERVATION_PENDING.

The immutable reference points in donor-inventory.json are the starting
snapshots, not final donor freezes. The companion recursive inventories
record Git tree entries (path, type, mode, SHA and size where supplied).
They are metadata, not backups of content. Branch names and tips are the
observed list, not all Git refs or reachability proof. Donors remain live.

Before transplant admission:

1. On a maintainer-controlled storage volume, create independent verified
   Git mirrors/bundles of both donors; include all accessible branches and tags.
   Record remote refs at capture, bundle verify, object fsck, re-open/restore
   witnesses and SHA-256 of every archive. Record unavailable refs, Git LFS,
   submodules, untracked local evidence and metadata limitations explicitly.
2. Preserve original issue/PR URLs, historical decisions, native return
   archives, raw logs and their hashes. No credential material or private
   local evidence is copied into Git. Inventory missing evidence.
3. Retain frozen protocol/conformance references, license/NOTICE files and
   test fixtures. Do not overwrite conflicting reference or license bytes.
4. Each import receipt must contain donor repo, exact commit/tree, source
   and destination paths, file modes, original Git blob and independent
   SHA-256, expected additions/removals, tests/resources/DocC/fixture
   inventory and API/symbol comparison. Byte-identical import first;
   later modifications are explicit reviewed commits.
5. Verify accepted donor deltas and final combined tree. Preserve evidence
   independently of a donor becoming archived. Never delete original
   repositories or rewrite their histories.

No backup archive or native restore has been executed by this scaffold.
Original evidence links:
- [Core Control Tower](https://github.com/ThorFuchs/Swift-MCP-Server/issues/31)
- [Core client audit](https://github.com/ThorFuchs/Swift-MCP-Server/issues/29)
- [HTTP Control Tower](https://github.com/ThorFuchs/Swift-MCP-Server-HTTP/issues/14)
- [A2.2b.2 external HTTP receipt](https://github.com/ThorFuchs/Swift-MCP-Server-HTTP/blob/51cd161d26209dad386254d82c8fbce547540e55/Docs/Release/CORE_A22B2_HTTP_REGRESSION.md)
