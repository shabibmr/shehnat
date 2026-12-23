# Investor illustrated Light theme — Home and Opportunity Details handoff

**Design reference:** 23 December 2026 owner-reviewed direction; planning reference, not production screenshot, financial contract or release approval.  
**Baseline:** `manual-test` `f76ca777c22aefd09c236babdbad46c78f71d8eb`.  
**Source:** prior interactive redesign preview, individual screen mockups, generated 2.5D asset study, and final light Home/Opportunity Details mockups in the owner design discussion. The temporary rendered previews are not available in the current workspace; this checked-in text specification and recovered generated artwork preserve the direction. Do not claim pixel-exact reproduction of missing preview files.

## Visual design contract

Use the [Modern v2 design direction](../../../../docs/design-system/modern-v2/README.md) and semantic production tokens, not hardcoded new palette or duplicate typography. Keep original approved logo and lockup untouched. Do not treat the conceptual ship icon/wordmark as a new logo. Compact header can use existing product title/approved mark. Use warm ivory #F7F8F5, white #FFFFFF, deep emerald #043B2B signature surface, #06503A primary, restrained #BD9E41 gold, charcoal #202923 and muted #66736B. Use actual shared semantic status tokens. Typography: current Manrope heading / Inter body and numeric roles / approved Arabic typeface; align dollar and quantity values correctly. Rounded controlled panels, space between sections; avoid heavy shadows, ornamental cards, decorative metrics, pill proliferation, animated balances and copied concept gradients if inconsistent with the design system. Existing supported Mint/appearance behavior remains; verify both.

Use illustration as a visual cue adjacent to the purposeful content, not decoration that competes with financial information. For small screens/large text, reduce illustration dimensions or place it below/across the section without clipping values. At wide widths follow existing adaptive rail and content-width design constraints. Keep selected and unselected navigation labels visible where feasible; preserve accessible names and focus. Required layouts must be readable at 320px and 200% text. Keep actions in reach and separate from footer terms, with adequate bottom safe area.

## Home — primary entry after authentication

```text
┌─────────────────────────────────────┐
│ SHEHNAT                      Inbox  │
│ Welcome back                        │
│ Hi, [verified current name]         │
├─────────────────────────────────────┤
│ Available to invest        [wallet] │
│ $12,500.00                  [2.5D]  │
│ USD wallet balance     visibility   │
│ [Add money]            [Withdraw]   │
├─────────────────────────────────────┤
│ My investments             View all │
│ Active capital     Settled profit   │
│ $8,000.00          $420.00          │
│ 2 active investments                │
├─────────────────────────────────────┤
│ Explore investments        View all │
│          [coffee 2.5D]              │
│ Coffee shipment          Brazil→UAE │
│ Minimum $500          60 days planned│
│ Funded 68%   ▰▰▰▰▰▰▰▱▱▱          │
├─────────────────────────────────────┤
│ Home Explore Investments Wallet Account│
└─────────────────────────────────────┘
```

All displayed figures above are fictional. Use verified existing backend reads and current account state; a consolidated balance label must mean what the authoritative balance represents. No fabricated available wallet, active capital, posted profit or funded percentage. A partial list is explicitly labelled, not a whole-account total. Avoid duplicate account action panels, posted statement/full settlement records and history on Home; retain pathways into Investments, Wallet and Account. Retain one relevant next action/notice when verification/restriction/recovery/required refresh applies, plus unread inbox shortcut. Home's greeting and amounts are owned by the current session and privacy toggle should mask appropriate figures consistently. If wallet or contributions gated, show accurate reason and required action rather than enabling command. Preserve first authenticated Demo invitation and profile switch; don't treat mockup as authorization to omit it. Verified empty account shows appropriate exploration prompt; data unavailable must not imply zero. Active capital and settled profit are separate; do not depict gross contributions as a current valuation.

**Compact structure:** 16px gutter, hero with artwork beside balance (size limited to avoid obscuring numbers), add/withdraw only if allowed. One clear financial summary with two figures; active holdings may show limited owned preview and link. One compact commodity card with name/route, minimum, planned cycle, funding progress, legible indicator and navigation to detail. Secondary facts (deal amount and quantities) stay accessible without hiding them: retain the #210 deal amount and quantity disclosure on cards/summary per existing approved product requirement, using a concise secondary row or disclosure after owner visual review, plus full detail. A UI sketch does not authorize removing any of those facts. On wider layouts adapt rather than add duplicate content.

## Opportunity details — from Explore or Home card

```text
┌─────────────────────────────────────┐
│ ← Opportunity details               │
│    [Open for funding]               │
│       [Coffee sacks, crate, beans]  │
│ Coffee shipment                     │
│ Brazil → UAE · Food & agriculture   │
├─────────────────────────────────────┤
│ Minimum investment    Planned cycle │
│ $500                  60 days       │
│ Funding progress      68%           │
│ $68,000                of $100,000  │
│ ▰▰▰▰▰▰▰▱▱▱      $32,000 remaining │
├─────────────────────────────────────┤
│ About this opportunity              │
│ Trade, quantities and funding terms ▾│
│ Documents and risk disclosures      ▾│
│ Capital at risk; cycle from full funding│
├─────────────────────────────────────┤
│ [Calculate my possible return]      │
│ [Invest now]                        │
└─────────────────────────────────────┘
```

All example data are fictional. In production preserve full deal amount and quantity/units, authoritative funding target/current allocation and remaining, expected sale/margin/cost and approved terms/conditions; amounts may differ from mockup. Show deal amount and quantity transparency within immediate overview or clearly labelled detail treatment validated by owner; do not require investment confirmation to obtain it. Show investor pool share with correct denominator and explain distinction from personal return, not as oversized ROI badge. Retain timing qualification (planned cycle starts upon full funding) and readable risk before participation. Distinguish current listing from historical investment versions by the existing contract. Preserve actual broker/capital/treasury/shareholder/exemption logic and threshold/state gating. If a detail is unavailable, say unavailable without inventing terms or hiding restriction. Disclosures require approved versions and current eligible records, with no unsupported documents, buyer/seller info or schedules assumed. Calculator entry uses current listing/funding and preserves valid draft amount handoff, not stale consent; keep full breakdown accessible and loss view. Confirm path must preserve existing review, versioned quantities, exact-cent constraints and receipt/recovery semantics. CTA disabled/recovery state tied to real eligible access and funding. Lead action is clear and accessible; when calculating, reviewing or blocked, use context-appropriate permitted action rather than forced invest CTA.

## Nine concept illustrations

![Generated SHEHNAT 2.5D reference atlas](assets/shehnat-illustration-atlas.webp)

The reference atlas is a compressed 900×900 RGBA-compatible WebP derivative of the generated 1254×1254 PNG (not a runtime production asset).
- Generated parent SHA-256: `1959bb8b0d7922e2d8f2a87f10d5bfcb44d89664ef5817bd8a4729a734e12af6`.
- Compressed reference SHA-256: `755b608ac4a0ab6d67e89d5e3a7e02af494008fd9aa6e3e3d4b52c82702dc064`; 169,010 bytes.
- Grid row-major (3×3): ship/trade, coffee, rice; wallet, calculator, globe/shipment tracking; secure identity, document upload, confirmation. Each illustration is an artistic concept, not a real trade, receipt or official certification.
- The checked-in atlas has transparency, some concept edges require review/cleanup before production; create individual optimized scoped assets with meaningful filenames and provenance, test at 1×/2×/3× display and on existing light/dark/mint surfaces. Do not alter the original logo or replace other working assets without review. Generic fallback neutral trade imagery for unmatched commodities; no real shipment status implied.
- Preferred illustration placement: wallet near balance; contextual commodity art per card/detail; calculator next to amount/result without dominating; globe/ship in timeline header; identity image in KYC header; upload art in proof flow; confirmation art only on authoritative confirmed result. Avoid illustrations in dense statement tables.

## Motion and state storyboard

| Context | Motion candidate | Required semantics and reduced-motion alternative |
| --- | --- | --- |
| Login / Home | Brief scene reveal/settle | Show readable controls first; no animation blocking sign-in or changing balance; static on reduced motion |
| Opportunity card/details | Commodity scene enters once | No changes to listing identity or approved amount, no fabricated funding |
| Funding progress | Interpolate old validated displayed percentage to new authoritative value | Preserve corresponding textual value; never animate fake funding or show completion prematurely |
| Calculator | Short action/section transition; result snaps to exact valid computed amount | No rolling financial numbers, no unsupported projected payout; reduced-motion immediate |
| Shipment tracking | Illustrative ship reveal, optional status transition on recorded change | No simulated geolocation/ETA; text and actual recorded milestone remain visible |
| Document upload | Tray animation on actual selection/upload status | Indeterminate until known; show upload result/recovery/validation, not implied verification |
| KYC | Brief guided step transition | Keep back/next, focus, preserved in-memory draft, validation; no loss of state |
| Acknowledgements | Single approved confirmation visual after exact validated command receipt | Separate pending, proof received, recorded, approval and actual payout; never animate a false success |

Use reduced-motion preference/system flag and static equivalents throughout. Avoid excessive looping, financial gamification, new dependencies, animation-delayed authorization or focus loss. Candidate motion timings 150–250ms controls and 400–800ms one-shot illustrations (measure and get design approval). No synthetic preview values enter live behavior.

## Review acceptance

- Compare implemented source-rendered Light/Home and Details using deterministic fixtures against this spec and the existing approved design system. Capture narrow/normal/wide, 200% text, RTL fixture, alternative supported appearance, reduced motion and states. Log exact SHA, screenshots, measurements and reviewers. No placeholder atlas as production proof.
- Design approval is separate from compliance wording review, financial contract checks, CI/native builds, consolidated browser and staging UAT. The planning PR must remain draft.
