# C1 illustrated foundation candidate

This is implementation-in-progress on the scoped foundation branch, not C0/C1 acceptance. The C0 test block was specific to the environment that ran C0: on 23 December 2026 the full Investor suite ran on the owner's Mac (Flutter 3.50.0, not the pinned 3.50.2) and passed 651/651 with clean static analysis at the commit that adds this sentence. That is engineering evidence, not acceptance; repeat it on 3.50.2. The supplemental validation workflow #213 has not merged as of this commit. On 24 December 2026 the owner approved merging this, with #215 and #216, into #212 ahead of that evidence. The exact-head checks and the owner's visual review are still required before acceptance.

- Preserve existing shared semantic theme tokens; original brand assets untouched.
- Exported four individual 360px WebP crops from the recovered generated parent (ship, coffee, rice, wallet), verified composited on ivory. Other five concepts remain reference-only for later work. Decorative, excluded from semantics; generic ship fallback for unknown products.
- Existing routing and keyboard/deep-link/redirect rules stay intact. Only the main shell labels change (Explore, Investments, Account); supported locale remains English. Existing adaptive rail and narrow/large-text fallback retained. No new dependency or lockfile changes.
- New foundation test covers name-based art selection, bounded artwork and navigation copy.
- IR-04/05 auth and KYC source unchanged; per approved C2 owner gate, broader changes wait. Existing source review is not test acceptance.
- Source reviewed against #188 and C0 overlap record; no prior branch overwritten, no source changes to financial producers, gates or authorization.
- Candidates require strict analyzer, exact lockfile, widget regression and visual capture on approved runner before integration. The local run above covers analysis and widget regression only.
