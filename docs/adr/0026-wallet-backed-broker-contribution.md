# Wallet-backed Broker contribution replaces Exposure limit

Status: accepted
Date: 2026-12-29

## Decision

We retire the platform- and owner-assigned per-broker **Exposure limit** and replace it with a **Wallet-backed Broker contribution** gate:

1. **Funding target** remains `Cost of goods + Planned step costs`. The Deal Broker chooses their **Broker contribution** percentage (`20%–90%` of the Funding target), which counts toward the target while Investors fund the rest.
2. **Submission (`Draft → In Review`):**
   - For standard Deal Brokers, the system checks that `available Wallet balance >= Broker contribution` (check-only; cash is **not** held/frozen during review).
   - **Strict Equity UI Isolation:** In the Deal Broker App, no fields, badges, options, or copy mentioning Equity, Shareholders, or Deposit waivers may be shown unless the authenticated user is designated as an Equity Shareholder. Only eligible Equity Shareholder trades may bypass the `$0` Wallet submission check for Deposit waiver review.
3. **Approval (`In Review → Live` or `Returned`):**
   - There is no `Approved (Awaiting Deposit)` pause for regular Listings.
   - If a Shareholder-Buyer **Deposit waiver** is granted, Treasury places the 20% stand-in contribution and the Listing moves straight to `Live`.
   - Otherwise, if `available Wallet balance >= Broker contribution`, approval atomically transfers the Broker contribution from `Wallet → Escrow` and moves the Listing straight to `Live`.
   - If the Wallet balance is short at approval time, the Listing is **automatically Returned** to the Deal Broker with a clear reason so they can top up and resubmit.

## Terminology

`Deal Broker deposit` is renamed to **Broker contribution** in `GLOSSARY.md`.

## Consequences

- Existing production migrations (`014`, `018`, `044`, `076`) and backend/Flutter flows that enforce `exposure_limit`, `default_exposure_limit`, or the manual `Approved → Pay Deposit → Live` step will need follow-up migrations and updates in a dedicated implementation task.
- A Deal Broker's concurrent deal capacity is now bounded solely by their real Wallet liquidity and reviewer approval (plus standard KYC, country, and market-price checks).
