# Investor navigation on the current baseline

The router provides 18 Investor paths and three server-authorized equity paths. The static [screen catalogue](../lib/router/screens.dart) describes these route destinations. The [product navigation specification](../../../docs/investor-app/navigation-and-screen-specification.md) describes 71 logical screens, including workflow steps, tabs, dialogs and requirements still in development.

| Area | Path | Behavior |
|---|---|---|
| Identity | `/welcome`, `/login`, `/register` | Restore session, Google sign-in and individual registration. |
| KYC | `/kyc`, `/kyc/status` | Work on an application and read the review state. Server access redirects users whose KYC requires action. |
| Home and opportunities | `/home`, `/shipments`, `/shipments/:id`, `/shipments/:id/invest` | Discover approved listings, read current terms and review an eligible contribution. |
| Portfolio | `/portfolio`, `/portfolio/:id?versionId=…` | Read own holdings, progress and available posted returns. The version query preserves historical terms. |
| Wallet | `/wallet`, `/wallet/add`, `/wallet/withdraw` | Read journal history and deposit history, or initiate a reviewed withdrawal against an eligible bank. |
| Profile | `/profile`, `/profile/bank-accounts`, `/profile/documents`, `/profile/notifications` | Account and KYC details, owned masked bank accounts, proof submission, verification status and versioned removal for approved investors, sign-out and the paginated inbox. |
| Equity | `/profile/equity`, `/profile/equity/capital`, `/profile/equity/treasury` | Server-authorized equity information and own posted Treasury distributions. |

The five shell destinations are Home, Explore, Investments, Wallet and You. These are visible labels only; canonical path roots remain `/home`, `/shipments`, `/portfolio`, `/wallet`, `/profile`. Existing indexed branch stacks, query parameters and access redirects remain unchanged. The compact shell uses a selected caption and destination tooltips when all five labels cannot fit; large-text wide rail retains the selected caption and tooltips. Web uses path routing under `/investor/`. [Issue #93](https://github.com/shabibmr/shehnat/issues/93) tracks unified Demo entry, the remaining logical screen mapping, and full browser/device acceptance.

See [logical screen reconciliation](LOGICAL_SCREEN_RECONCILIATION.md) for the preliminary all-71 product mapping, including runtime/product ID differences and open requirements. Do not equate 21 route destinations with 71 implemented or accepted screens.
