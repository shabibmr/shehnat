# Shehnat Admin (web)

The staff Admin for the production backend: React 19, Vite and strict TypeScript. It currently covers reviewing identity KYC, Deal Broker registrations and listings. "Deal Broker" is the product term; the API and database still call it "manager" (see GLOSSARY.md).

## Run it

```sh
cd production/admin
cp .env.example .env      # fill in Firebase values, or use isolated dev token
npm ci
npm run dev               # http://localhost:5173, proxies /api to VITE_API_TARGET
```

The backend (`production/backend`) must be running, by default on `http://localhost:8080`.

| Script | What it does |
|---|---|
| `npm run dev` | Dev server with the API proxy |
| `npm run build` | Type-check, then build to `dist/` |
| `npm run typecheck` | Type-check only |
| `npm test` | Unit tests (Vitest) |
| `npm run gen:api` | Write OpenAPI types to `src/api/schema.d.ts` from a running backend with `ENABLE_SWAGGER=true` |

## Sign-in

- **Firebase (default):** a staff username and password, or Google, with Firebase ID tokens; backend issuer/audience must match. Staff MFA and token-age validation are enforced by the backend configuration. The Admin refreshes tokens at ten minutes.
- **Dev token (`VITE_AUTH_MODE=dev`):** paste a bearer token. It works only under `npm run dev`; a production build ignores the setting.

Only accounts with `accountType: "staff"` get in. Each endpoint checks permissions on the server; the client does not decide access.

## Screens

| Route | Backend | Status |
|---|---|---|
| `/approvals` | `GET /staff/approvals`, `POST /staff/approvals/:id/actions` | Queue, assign and unassign |
| `/kyc/:id` | `/staff/kyc/:id` with checks, decision and documents | Full review |
| `/deal-broker-registrations/:id` | `/staff/manager-applications/:id` with decision and documents | Detail shown generically; decision with exposure limit |
| `/listing-reviews/:id` | `/staff/listing-reviews/:id` with decision | Assessments and decision; recording an assessment is not built |
| `/listings`, `/listings/:id` | `/staff/listings` | In-review list; detail shown generically |
| `/roles` | `GET`, `POST /staff/roles`, `PATCH /staff/roles/:id` | Owner and staff managers: custom staff roles made of permission ticks (ADR 0028) |

`:id` on the review routes is the approval request ID from the queue.

## Conventions

- **Money:** the API sends integer cents, and bigint columns arrive as strings. Format with `usd()` in `src/lib/format.ts`, which uses BigInt and never floats. Convert typed dollars with `usdToCents()`.
- **Business rules stay on the server.** The Admin only shows data and submits decisions. This keeps a later move to another client cheap.
- **Styling:** use the brand tokens in `src/styles/tokens.css`, copied from `docs/design-system/tokens.json`. Use logical CSS properties for RTL, add no shadows, and show status as a word, never colour alone.
- **Concurrency:** every decision sends the record's `version`. A `stale_version` or `stale_review` error means someone else changed the record, so reload it.

## Deployment

Serve `dist/` from the same origin as the API, or behind a reverse proxy that routes `/api` to the backend. The backend has no CORS setup. Add a strict Content Security Policy at the proxy, and allow `connect-src` for Firebase.

## Historical initial-slice notes (superseded; consult TASKS.md)

- Typed responses for the Deal Broker registration and listing detail screens. They wait for backend response schemas, then `gen:api`.
- Recording a market assessment, treasury queues, settings, staff and role management, and audit search.
- Real OIDC provider configuration and MFA.
- Component tests and CI.

For the disposable PostgreSQL 18 integration harness, see [local runbook](../local/README.md) and [ADM-006 tasks](docs/ADM-006-TASKS.md). Staging acceptance remains separate.
