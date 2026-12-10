# Schema catalogue — 74 tables
37 tables have physical definitions (001 foundation, 002 party, 003 common services); remaining 37 are logical candidates, not executable migrations.

## IAM (5)
- `users`
- `roles`
- `permissions`
- `role_permissions`
- `user_roles`

## Party (7)
- `parties`
- `party_addresses`
- `party_contacts`
- `party_bank_accounts`
- `party_roles`
- `manager_profiles`
- `party_restrictions`

## Onboarding (4)
- `applications`
- `application_versions`
- `compliance_checks`
- `country_restrictions`

## Master (5)
- `countries`
- `product_categories`
- `expense_categories`
- `system_settings`
- `financial_rule_versions`

## Approvals (5)
- `approval_workflows`
- `approval_workflow_steps`
- `approval_subjects`
- `approval_requests`
- `approval_actions`

## Listing (6)
- `listings`
- `listing_versions`
- `listing_parties`
- `listing_status_history`
- `listing_deposit_waivers`
- `listing_market_assessments`

## Shipment (9)
- `shipments`
- `shipment_items`
- `shipment_stages`
- `shipment_stage_history`
- `step_templates`
- `step_template_items`
- `shipment_steps`
- `shipment_step_requirements`
- `shipment_plan_changes`

## Funding (3)
- `contributions`
- `funding_requests`
- `contribution_refunds`

## Trade finance (6)
- `shipment_expenses`
- `expense_payments`
- `shipment_sales`
- `shipment_sale_receipts`
- `sale_proceeds_utilizations`
- `shipment_resolutions`

## Ledger (5)
- `ledger_accounts`
- `ledger_transactions`
- `ledger_entries`
- `fund_holds`
- `ledger_reconciliations`

## Payments (4)
- `payment_requests`
- `payment_transactions`
- `payment_webhook_events`
- `withdrawals`

## Settlement (4)
- `settlements`
- `settlement_versions`
- `settlement_allocations`
- `settlement_distributions`

## Documents (4)
- `documents`
- `document_versions`
- `document_links`
- `document_access_logs`

## System (7)
- `audit_logs`
- `notifications`
- `comments`
- `legal_documents`
- `user_consents`
- `idempotency_keys`
- `outbox_events`
