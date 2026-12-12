# Backend Batch 3 iteration 5 — 2026-12-12

Accepted engineering evidence at 6fb1c5e6e4e42654040135dba0aea56a21f6eb2f: all eleven applicable PR #90 workflows passed. PG17 job 150561664927 and PG18 job 150561664563 each 203/203, zero skips/failures; database 48952150782 all 12 jobs passed including restored PG17 Batch 2 and both Batch 3 upgrades. Browser policy passed, three browser jobs correctly deferred. Exact API drift passed. Synthetic 366-day reporting measurement 4.047 ms (PG17 backend), 5.380 ms (PG18); not workload certification.

Debian security assessment artifact 16607139577, run 48952150760, archive SHA256 e8993524a248e69863947a3c3158af27aa101277708b85187952dddb38bb46ab verified against downloaded archive. Tracker retrieved 2026-12-12T08:26:30Z SHA256 4f90984211235ba7003fd09e8708568705c834a5bc2e9e5418c7abcc75b1a5fd. Production image ID sha256:770b674b15b644c741a5db2af32a74e0411fdf5cf56e7882fc5d34df65ba8180; staging sha256:c111387480dab0742ee9474273a5f361974415e3b2d06e948fdbec805b6f811e.

Production 63 source packages, 129 findings (115 open,13 installed before fix,1 undetermined), 16 source packages without tracker entries. Staging 86 source packages,245 findings (229 open,13 installed before fix,3 undetermined),20 absent tracker entries. These are source-package/advisory records not distinct proven exploitable CVEs.

Both images have the same 13 known fixed-version gaps:
- glibc 2.36-9+deb12u14 -> 2.36-9+deb12u15: CVE-2026-115819, CVE-2026-121758, CVE-2026-126765, CVE-2026-136270.
- libzstd 1.5.4+dfsg2-5 -> 1.5.4+dfsg2-5+deb12u1: CVE-2026-124851.
- pam 1.5.2-6+deb12u2 -> 1.5.2-6+deb12u3: CVE-2024-22365, CVE-2025-6020.
- util-linux 2.38.1-5+deb12u3 -> 2.38.1-5+deb12u4: CVE-2026-13595, CVE-2026-27456, CVE-2026-53613, CVE-2026-53615.
- zlib 1:1.2.13.dfsg-1 -> 1:1.2.13.dfsg-1+deb12u1: CVE-2026-27171, CVE-2026-85091.

Candidate change: target the sixteen actual installed binary packages from these five sources using signed configured Debian repositories, --only-upgrade, validate every installed source/version against the observed tracker minimum. Preserve immutable Node base digest, no guessed exact binary pin. Fail build if fixed floor unavailable. Rebuild and reassess exact image artifacts; actual availability, install and scanner results pending. Mutable signed repository package resolution is not full reproducibility/provenance certification. Open/undetermined/no-entry findings need separate review, not silently accepted.

Additional engineering: actual shipment notice wrong-lease denial and no notification side effect, populated report repeated 20-query exact snapshot/timing regression, disposable worker bounded consecutive failed-cycle shutdown with connection release before fatal exit and no raw error details. Five-cycle limit applies only to explicitly disposable entry, not production policy. No new provider, financial, settlement or legal activation. New tests pending. Domain coverage remains incomplete; no claims of production load or supervision acceptance. All seven Batch 3 residuals remain open; all 25 residual IDs preserved. No historical or candidate migration modified, 139 remains collision-blocked pending operator-verified history, no other PR or original branch changes.
