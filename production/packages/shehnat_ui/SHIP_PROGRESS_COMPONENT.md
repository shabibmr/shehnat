# Ship Progress Component — independent shared UI candidate

Baseline: manual-test c15cbec5cda9bfc0398b908d0758259b6c39a0ce, after merged #212.
Separate from #228 (design only) and #229 (parallel Home implementation).
No existing consumer or shared gallery file is modified, including the existing
funding progress component modified by #229.

## API

- `ShehnatShipProgressIndicator(basisPoints: 4100, label: localizedLabel,
  unavailableLabel: localizedUnavailable)`: compact, exact server-provided
  basis points. Null/out-of-range shows unavailable; no fabricated zero.
- `ShehnatShipProgressIndicator.indeterminate(label: localizedLoading)`:
  non-cumulative traveling segment and moving ship, no percentage.
- `ShehnatShipLoading(loading: state.isLoading, label: localizedLoading,
  child: content)`: native cross-fade/size transition; content stays mounted.
  It does not start work, mark success, navigate, add delays, or replace any
  operation lock or existing failure/uncertain-result safeguards.
- All consumers must pass localized labels and authoritative state. Animation
  may be disabled explicitly; system reduced motion and TickerMode are respected.
- Existing original Dimensions shipment art is already implemented as native
  SVG-derived vector geometry. No new SVG decoder/assets or dependencies.
- Distinct from Investor hero webp shipment art, which remains untouched.

## Review

From production/investor, debug preview:
`flutter run -t tool/ship_progress_gallery.dart`.
Focused test: `flutter test test/shehnat_ship_progress_indicator_test.dart`.

The local executor does not contain Flutter/Dart. These tests are authored,
not executed or claimed passed. Hosted mandatory checks are not bypassed.
Request exact-head strict analyzer, unit/widget tests, shared consumer
compatibility and applicable native/web gates in accordance with CI Policy V2.
Review the animation on small/wide screens, dark/mint/light, large text,
RTL, screen readers and real hardware before first adoption. No route,
Home, Demo, financial logic, dependency, CI, staging, or service changes.
