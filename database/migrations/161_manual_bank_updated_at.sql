BEGIN;
-- Issue #136: the money tables record when they last changed.
ALTER TABLE public.manual_topups ADD COLUMN updated_at timestamptz NOT NULL DEFAULT now();
ALTER TABLE public.manual_topup_reversals ADD COLUMN updated_at timestamptz NOT NULL DEFAULT now();
ALTER TABLE public.withdrawal_payouts ADD COLUMN updated_at timestamptz NOT NULL DEFAULT now(),
 ADD COLUMN version integer NOT NULL DEFAULT 1 CHECK(version>0);
-- Trigger names sort after the guard_ triggers, so the guards compare what the command wrote.
CREATE FUNCTION public.touch_updated_at() RETURNS trigger
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 NEW.updated_at:=now();
 RETURN NEW;
END $$;
CREATE FUNCTION public.touch_withdrawal_payout() RETURNS trigger
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 NEW.updated_at:=now();
 NEW.version:=OLD.version+1;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.touch_updated_at(),public.touch_withdrawal_payout() FROM PUBLIC;
CREATE TRIGGER touch_manual_topup BEFORE UPDATE ON public.manual_topups FOR EACH ROW EXECUTE FUNCTION public.touch_updated_at();
CREATE TRIGGER touch_manual_topup_reversal BEFORE UPDATE ON public.manual_topup_reversals FOR EACH ROW EXECUTE FUNCTION public.touch_updated_at();
CREATE TRIGGER touch_withdrawal_payout BEFORE UPDATE ON public.withdrawal_payouts FOR EACH ROW EXECUTE FUNCTION public.touch_withdrawal_payout();
COMMIT;
