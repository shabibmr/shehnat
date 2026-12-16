# Admin design-system acceptance (all workstreams)

Status: **mandatory engineering acceptance for new or modified Admin UI; full visual conformity remains unverified**.
Established 2026-12-11 against main `69ef407b008f820e3ad4c6fc67bcd2ef4fc88365` for Batch 1 (IAM, review queue, KYC, Deal Broker, audit/notifications); also applies to subsequent Admin work.

## Reference resolution

- The supplied `design-system.pdf` (10 December 2026) is the user's authoritative visual reference. Its available one-page preview was inspected, but the page is a very long reduced screenshot, has no extractable text, and original bytes were not accessible for high-resolution inspection. Exact color, type, size and component measurements cannot be confirmed. Do not infer values by sampling a reduced monochrome-looking preview.
- [Accepted ADR 0005](../../../docs/adr/0005-one-brand-theme.md) and [repository web design specification](../../../docs/design-system.md) describe the earlier accepted one-brand theme: semantic green action color, light surfaces, flat components, visible status labels, logical layout, accessible interaction, and neutral labelled projections.
- [MockUI v4 design notes](../../../MockUI/v4-plan/DESIGN-SYSTEM.md) explicitly say the paper-column design is a prototype and not an automatic replacement of the production specification. Do not silently promote it.
- Current Admin [tokens](../src/styles/tokens.css) and [styles](../src/styles/app.css) are the operational implementation. Their cited source `docs/design-system/tokens.json` does not exist on the audited main. Their Manrope/Inter typography, ivory palette, spacing and radius differ from the repository specification. The existing sidebar breakpoint and small text also require review. No new palette or global theme migration is approved by this document.
- Preserve the current operational theme for feature work until the authoritative reference can be read precisely. A coordinated token/component migration, if required, must be shared rather than repeated in each feature. Do not claim pixel-level conformity or mark ADM-004/091/092/093/098 reaccepted merely because existing styles were reused.

## Architecture rules for new work

1. UI consumes shared primitives in `src/components` and named classes in `src/styles`. Theme values are centralized in `src/styles/tokens.css`; use semantic/role tokens. No hard-coded feature palettes, per-page font definitions, inline presentation styles or arbitrary shadows/gradients. Add a documented shared role token only when existing tokens cannot express it and its authoritative value is verified.
2. Reuse Page, Card, Status, Empty, ErrorNote, Loading and existing controls. Promote repeated patterns into a shared component and central stylesheet; do not copy a separate implementation into each branch.
3. Use logical dimensions, spacing and alignment; wrap long names, IDs and errors. Preserve logical reading order, 44px minimum interactive targets (48px primary), visible labels and focus, and a readable empty/loading/error state. Keep required helper text legible, avoid color-only meanings, retain screen-reader names and reduced-motion support.
4. Preserve one clear primary action, deliberate confirmation for consequential actions, reason fields and version-aware stale-record handling. Never simulate a permission, financial outcome or live data state to match a mock.
5. Format money with the existing exact-cent helpers, isolate number/ID direction where needed, label estimates as expected and distinguish actual execution from approval. Preserve all existing security, financial and Sharia gates.
6. Sensitive previews/history must not introduce persistent caching, public URLs, exposed documents, unsanitized markup or weaker authorization. Keep access decisions server-side.

## Acceptance evidence required per changed screen

- [ ] Identify source reference and any unresolved reference conflict; review against the approved visual reference and existing components.
- [ ] Inspect token use and absence of feature-local visual styles; shared component reuse and no duplicated theme.
- [ ] Capture and inspect real rendered screens at 320, 360, 768, 1024 and 1440 CSS pixels; no page-level overflow, clipping or inaccessible controls, including long strings, empty/error/pending states and content zoom.
- [ ] Verify keyboard navigation, visible focus, screen-reader names, status without color, contrast (WCAG AA), and reduced motion. Check RTL layout and isolated amounts/identifiers without claiming complete Arabic translation.
- [ ] Verify normal and denied/stale paths with real backend authorization, including maker-checker and exact amounts when applicable. Test browser-dependent capabilities (PDF/image) separately.
- [ ] Run applicable unit/typecheck/build/real-browser CI, record exact commit/job evidence and preserve staging UAT as separate. No weakening of tests, generated API schema drift enforcement or release controls.

## Batch 1 application

| Workstream | Design emphasis |
| --- | --- |
| KYC ADM-039/040 | Shared evidence disclosure, private bounded viewer, readable audit/history rows, no cached or public evidence. |
| IAM ADM-020/021/075 | Permission-aware navigation, identity/role display, clearly confirmed owner-only staff changes. |
| Review queue ADM-026/027 | Labelled filters, authorized pagination, readable status and assignment, responsive queue. |
| Deal Broker ADM-049 | Exact exposure amounts and history, explicit suspension/reactivation, eligibility and clear confirmation. |
| Audit/notifications ADM-087/088 | Searchable authorized log and scoped inbox, labelled pagination, export/read-state feedback. |

Coordinate the common acceptance document and shared components during integration. The KYC branch is the initial implementation slice, not a merged foundation or completed visual acceptance. Other branches should adopt this checklist in their next substantive commit rather than create tracker-only CI runs. Do not change root or canonical task completion markers before integration.
