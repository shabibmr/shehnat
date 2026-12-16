# INV-14 inbox engineering candidate

Migration 071 adds owner-scoped delivered in-app notification retrieval, unread count, UUID cursor and idempotent read marker. No raw payload, template identifier, delivery-provider reference or recipient ID returned. Client displays generic account notice metadata only until approved template and recipient policy exists. No arbitrary deep link, delivery worker, push/email/SMS, notification preference policy or outbox mutation is introduced. Existing notification dedupe and delivery infrastructure is unchanged. Server owns read markers; no client direct table grants.

Remaining: approve event/template/recipient mapping and safe content, preferences and channel policy; implement transactional dispatch and provider adapters, lease/retry and reconciliation tests; add full paging/ownership HTTP tests and live staging/device acceptance.
