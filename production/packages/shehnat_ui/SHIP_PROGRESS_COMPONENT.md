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

### Gallery walkthrough

1. Select **0%**, **41.05%**, or **100%**, or scrub the slider. At 41.05%,
   the two wave layers, wake and ship animate while the value stays fixed.
   Select **75%** to see the ship pull the water forward. At **100%**, it
   settles at the destination. **Missing**, **Below range**, and **Above range** show Unavailable.
2. Watch the indeterminate ship carry a short segment back and forth without
   a percentage. Try the compact size, Mint theme, and Arabic RTL controls.
3. Hide the indicator labels, then disable widget animation, pause the
   indicator tickers, or simulate reduced motion. Static indicators still
   show their labels. The reduced-motion switch also accepts the platform
   setting regardless of the switch position.
4. Type into the text field and press the test action. Start loading to
   replace the interactive content with an animated indicator. Finish loading
   to see the same text and action count. Repeat with reduced motion or
   widget animation disabled to see the immediate swap.

Review on small and wide screens, with large text, RTL, screen readers, and
real hardware before first adoption.
