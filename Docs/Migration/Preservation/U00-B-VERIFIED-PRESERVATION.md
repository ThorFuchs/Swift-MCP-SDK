# U00-B — Verified donor preservation

Disposition: RUNNER_PREPARED / NATIVE_CUSTODY_NOT_RUN.
Date: 2026-11-30. Parent: a89ccceff067968345962c507aa7a82c220722ea (U00-D).

U00-A/C/D source inventories are not content backups. Do this before
actual transplantation; live donor audits continue, no donor freeze or
remote mutation. Keep U01 native SwiftPM admission separate.

## Immutable inputs

Core main audit snapshot 1b44c3c91d9f1ce128401e3ba2679555c11ab700,
tree 0e48f0d522a45115f7acfa6b38c45d0742ffa082.
HTTP main audit snapshot 2cbedd510b15f510c24373ea45ca4fc9cf754cbe,
tree fabf6c96283058dad4fc9cae4667d0b73966dba1.
Both observed unchanged during preparation. The runner captures live
advertised refs, and separately checks the immutable audit snapshots.
A later main advance is not itself an error if its original anchor
remains obtainable; ref movement during one capture is HOLD.

The runner consumes the six original JSON inventory/overlay/source files
from an exact clean SDK checkout and archives their original bytes.
It derives 19 Core and 24 HTTP unique historical commit anchors (41
recorded branch tips plus the additional comparison bases). All ten
overlay comparisons and their base/merge-base identities are retained.
The other Swift-JSON source anchors remain external references, not donor
Git-custody claims. No hard-coded assumption about today's branch count.

## U00-B.1 — Git object custody

Run Scripts/preserve-donors.py on a maintainer-controlled mounted
storage volume, in a NEW output directory outside the source checkout.
Python 3.9+ and Git with bundle and rev-list support; use existing
authenticated Git access, no sudo or credential configuration changes.
Check actual free storage first, no arbitrary storage floor. Mirror,
bundle and restored bare repository each consume storage. Keep all
results, including failures; no deletion or pruning of existing data.

For each donor:
1. Capture all advertised refs and symbolic HEAD with ls-remote --symref;
   mirror clone without local hardlink optimization. Require exact refs.
2. Pin explicitly inventoried commit anchors only inside the private
   mirror, fetching the exact commit if absent. No push. Reject missing
   anchor, noncommit, namespace collision, or any ref drift between
   capture and post-clone observation.
3. Reject shallow/alternate/promisor object stores; fsck --full --strict.
   Inventory reachable Git object identities. Verify exact audit commit
   and tree, recursive path/type/mode/size/blob metadata.
4. Independently hash each actual audited blob (Git SHA-1 object identity
   and SHA-256 content), including symlink bytes without dereferencing.
   Core: compare all 194 frozen Reference path/blob/size/SHA-256 records
   against Contracts/reference-manifest.json; bundled schema must match
   frozen schema. No normative schema edit.
5. Create complete Git bundle --all, hash it; initialize a fresh empty
   bare restore, verify bundle in empty repository, fetch exclusively
   from the local bundle and restore symbolic HEAD. fsck again, compare
   all expected refs, reachable objects, tree and independently rehashed
   snapshot bytes. Require unchanged bundle hash. No reliance on mirror
   as alternate or on network for restore.
6. Keep mirrors, bundles, restored repos and private command output on
   the chosen volume. Return only the small u00b-return.tar.gz containing
   input metadata, exact ref and object-ID inventories, per-path hashes,
   command exit/hash ledger and receipt with bundle hashes/sizes, plus
   SHA256SUMS.json. Raw command logs and bundle bytes stay private.
   Inspect metadata before sharing; Git refs may disclose internal work.

Expected scoped marker PASS_GIT_CUSTODY_ONLY requires both donors,
948 recursive entries, 687 blob entries in both mirror and restored
snapshot (1,374 content reads), 194 exact Core reference hashes and
all 43 audit commit anchors; actual reachable object/ref totals are
measured, not predeclared. Ordinary failures return HOLD plus metadata
archive if storage allows. Failure to create output or archive must not
be interpreted as PASS. The reviewed return is not an independent
rehash of retained bundle bytes by the remote reviewer; later re-open
those files locally using their hashes.

Limitations: advertised refs + explicit anchors, not inaccessible
GitHub refs, deleted unreachable objects, reflogs or local-only worktrees.
Git bundle preserves LFS pointers and gitlinks, not their external
payloads. The script reports pointer/gitlink candidates in the two main
audit snapshots; historical LFS/submodule data needs separate inventory.
GitHub issue/PR contents, attachments and CI artifacts are not Git
objects. Both copies on one physical volume are independent logical
restore, not off-volume disaster redundancy. These limitations must
be explicitly reconciled for full U00-B admission.

## Preparation evidence (not donor custody)

Script Git blob 19fa6d6cd08531761423a4d048165f2d6458ddf8, SHA-256
3dd5540481db7999f0e31f5614b843bc090b0a16bdb470a4bc3db62900da9218.
The exact bytes were locally tested with Python 3.13.5 / Git 2.47.3
on Linux. Embedded selftest 4/4: actual synthetic mirror/bundle/empty
restore with branch advance, historical commit, annotated tag, binary
blob, symlink and LFS pointer; reject wrong tree metadata, missing ref
inventory, missing symbolic remote HEAD. Remote blob creation matched
the independently computed local Git object SHA. No production donor
clone or restore, actual 194-reference digest check, remote auth,
macOS execution, historical ref-drift exercise or native archive copy
has run. User must run selftest again on actual host.

## U00-B.2 — private evidence custody (PENDING)

Git history is not the native qualification archive. Create an explicit
evidence inventory with donor, gate, exact candidate commit/tree, original
archive name, expected bytes/hash when recorded, evidence link and local
custody status. Use original native Return Packages and raw logs from
the maintainer's selected Backup directories or other authorized sources;
do not sweep personal files, execute archived content, copy credentials,
or overwrite existing evidence. Include accepted and failed/RED/HOLD
receipts, relevant active audit candidates and HTTP H1/B3/CT01,
G0/G1.1 and H3/H4/H5 preparation evidence. Re-open referenced receipts
and compare actual bytes to their recorded SHA-256; document missing
archives or unavailable logs instead of inventing a hash. Preserve
reference and fixture provenance, licenses and notices, issue/PR links
and any external attachments/CI evidence needed by an admission gate.
Separate reviewer metadata from private original bytes. Source owners
continue their active work; a later final U07 capture will reconcile
new accepted deltas. No automatic remote upload of private evidence.

## U00-B.3 — admission (PENDING)

After actual Git return review, independently confirm complete
required anchor/ref and per-path/source byte checks, reference
SHA-256, native evidence coverage, known exclusions and custody
locations. Resolve LFS/submodule/local-only material if applicable,
and establish an independent off-volume copy or explicit maintainer
risk decision. No migration from a missing or incomplete custody
receipt. Preserve original donor repos and their histories. U01
native scaffold admission and U02 dependency probes follow; all
production API/security/platform and RC1 gates unchanged.

No real donor data captured by this commit; no backup completion,
transplant, merge, CI, tag or release.
