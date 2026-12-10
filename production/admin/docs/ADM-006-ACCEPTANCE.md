# ADM-006 acceptance evidence (draft)

No acceptance claimed. Record actual PG18 and browser run IDs, Node/npm/PG versions, test totals/skips, actual database/runtime checks, scenario-by-scenario results, defect corrections and merged SHA here. Full workflow coverage remains open. Synthetic identity and scanner do not establish live Firebase or ClamAV acceptance. Do not mark ADM-006 complete before all required acceptance criteria pass.

Initial browser push job 149499061463 (run 48643466618) failed before stack startup: Playwright 1.56.1 does not support the ubuntu-latest runner's Ubuntu 26.04. Pin browser runner to Ubuntu 24.04; keep locked dependency and original assertions. Fresh verification required.
