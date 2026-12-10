BEGIN;
SET LOCAL search_path=public,pg_catalog;
INSERT INTO ledger_accounts(code,kind) VALUES ('platform:treasury','treasury'),('platform:reserve','reserve'),('platform:revenue','revenue'),('external:clearing','external') ON CONFLICT(code) DO NOTHING;
-- No opening balances, bank credentials, live providers or financial rule approval.
COMMIT;
