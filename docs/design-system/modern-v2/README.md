# SHEHNAT Modern Light — v2.0 design candidate

**16 December 2026 · manual-test · Base cb3e6c029d005b641494767ddb5b3a38aca98842**

[Open the component gallery](preview.html) locally from a repository checkout. It uses the exact supplied logo and bundled fonts, needs no backend or external services, and contains synthetic data only. See [tokens.json](tokens.json), [tokens.css](tokens.css), and [component contracts](COMPONENTS.md).

## Direction

Modern, restrained fintech: ivory and white dominate, emerald establishes hierarchy and actions, gold is a small signature accent. Premium quality comes from whitespace, precise typography, aligned financial data, and authentic trade photography where approved. No metallic gradients, heavy decoration, ornamental frames, shadows, or new status colors. One high-emphasis deep-emerald wallet panel per view, with neutral supporting cards. Use low-contrast route motifs only away from text. The gallery interprets the modern redesign rather than copying every artifact of generated concept imagery.

## Brand and precedence

Use the [original PNG](../../../production/packages/shehnat_ui/assets/images/logo.png) unchanged, at least 160px wide, with clear space on quiet ivory/white. No recreated wordmark, cropped symbol, stretching or recoloring. Use the full lockup on welcome/about; compact headers use text titles until the final symbol master is supplied. The Demo SVG is a draft. Keep the tagline inside the logo artwork; do not add certification or guaranteed-return claims.

This candidate selects existing [production Light tokens](../../../production/packages/shehnat_ui/lib/src/tokens.dart) over the conflicting sand web spec and paper-column MockUI v4. Mint is preserved and outside this handoff. All 22 semantic Light roles are copied exactly. The original [design system](../README.md) remains intact pending explicit product adoption.

| Role | Value | Usage |
|---|---|---|
| Primary | #06503A | Actions, links and active navigation |
| Signature | #043B2B | Wallet and feature panels |
| Gold | #BD9E41 | Restrained accent; text only on deep emerald |
| Canvas | #F7F8F5 | Page background |
| Surface | #FFFFFF | Cards and forms |
| Subtle | #E7EDE8 | Selection and tracks |
| Ink | #202923 | Primary text |
| Muted | #66736B | Secondary text on white/ivory, not sage |
| Border | #DCE3DD | Decorative boundaries |
| Strong border | #66736B | Input boundaries |
| Positive | #287A52 | Status icon and label |
| Attention | #A66B16 | Icon/border; label in charcoal |
| Negative | #B33A36 | Error and destructive action |

Typography matches [Flutter theme](../../../production/packages/shehnat_ui/lib/src/theme.dart): Manrope 600 titles 40/48, 24/36, 20/28 and 18/28; Inter 16/24 body, 14/20 secondary, 13/18 caption, 14/20 semibold labels; Inter 36/44 tabular KPI; IBM Plex Sans Arabic 16/28. Use logical directions and isolate amounts and identifiers LTR. 8px grid, 16px mobile gutter, 24px card padding, 8/12/20px control/card/panel radius. Minimum 44px tap area and 48px buttons. 2px focus ring with 2px offset; 150–250ms transitions, reduced-motion alternative; no animated balance counts.

## Adoption and validation

Use semantic roles through ShehnatTokens.of(context). Preserve existing BLoCs, routes, APIs and financial gates. The proposed desktop content max 1120px and 32px gutters are new layout guidance, not existing behavior. Keep adaptive shell rules (rail at width >=840 and height >=480; extended at >=1200 subject to large text). Validate 320/360/390px, tablet 768px, desktop 1024/1440px, large text, RTL, contrast, keyboard and screen readers. Test loading/empty/error/restricted states and financial sources; run visual regression, applicable CI and staging UAT before production acceptance. No runtime changes, financial policy changes, migrations, deployment or release approval are implied.

## Shared Flutter adoption on manual-test

Initial shared-component implementation is present in `production/packages/shehnat_ui`: token-backed shapes, controls, field states, callout tones, RTL amount isolation, net separators, signature KPI panels, funding-progress and quick-action primitives. Existing screen compositions are not automatically replaced. Runtime acceptance is outstanding; see the Investor regression test `production/investor/test/modern_ui_components_test.dart`.
