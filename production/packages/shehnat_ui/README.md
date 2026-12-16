# Shehnat UI

Vendored from the Shehnat design-system handoff created in this chat from the supplied brand assets. Investor App usage is described in `../../investor/README.md`. The app consumes the Light theme; no theme picker is enabled.

Fonts and OFL licenses are bundled under `assets/fonts`. Logo artwork is the supplied original PNG. This package contains visual components only; the host app owns monetary parsing, eligibility, API calls and ledger behavior.

## Modern Light v2 candidate

See [the design handoff](../../../docs/design-system/modern-v2/README.md). The shared widgets now expose token-backed control shapes, flat buttons, primary hover, persistent field labels, caller-controlled read-only/obscure field options, explicit callout tones, LTR financial figures and stronger net separators. Signature KPIs use the 20dp feature radius. New visual-only widgets: `ShehnatFundingProgress` takes nullable authoritative basis points and supplied labels, and `ShehnatQuickAction` takes a nullable callback. Neither owns permission checks or financial commands. Existing constructors remain compatible and the Light/Mint color roles, assets, package version and dependencies remain unchanged. Hosts must explicitly adopt new widgets; acceptance requires actual Flutter analysis, tests and platform builds.
