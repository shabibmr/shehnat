BEGIN;
-- Stored event code only. Payloads stay in the database: they can hold
-- amounts, reasons, bank references and internal identifiers.
CREATE OR REPLACE FUNCTION public.investor_inbox(p_actor uuid,p_before uuid,p_unread boolean)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE rows jsonb; unread_count bigint;
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.users u JOIN public.parties p ON p.user_id=u.id
 WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer') THEN
 RAISE EXCEPTION 'customer required' USING ERRCODE='42501'; END IF;
 IF p_unread IS NULL THEN RAISE EXCEPTION 'invalid filter' USING ERRCODE='22023'; END IF;
 SELECT count(*) INTO unread_count FROM public.notifications
 WHERE recipient_user_id=p_actor AND channel='in_app' AND status='delivered' AND read_at IS NULL;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.id DESC),'[]'::jsonb) INTO rows
 FROM (SELECT n.id,n.created_at,n.delivered_at,n.read_at,
  CASE WHEN n.template_code IN (
   'kyc.submitted','kyc.approved','kyc.rejected','kyc.returned',
   'manager.submitted','manager.approved','manager.rejected','manager.returned','registration.reopened',
   'listing.approved','listing.review_closed','listing.funded','listing.withdrawn',
   'overrun.approve','overrun.reject','overrun.cancel','overrun.execute',
   'proceeds.approve','proceeds.reject','proceeds.cancel','proceeds.consumed',
   'shipment.activate','shipment.start','shipment.complete','shipment.verify',
   'shipment.amendment_applied','shipment.delay_reported','shipment.delay_resolved',
   'expense.proposed','expense.approved','expense.rejected','expense.closed',
   'withdrawal.pending','withdrawal.review','withdrawal.approved','withdrawal.rejected','withdrawal.paid','withdrawal.failed',
   'contribution.refunded','wallet.topup_credited','wallet.topup_reversed'
  ) THEN n.template_code ELSE 'account_notice' END AS notice
 FROM public.notifications n WHERE n.recipient_user_id=p_actor AND n.channel='in_app'
 AND n.status='delivered' AND (NOT p_unread OR n.read_at IS NULL)
 AND (p_before IS NULL OR n.id<p_before) ORDER BY n.id DESC LIMIT 51) q;
 RETURN jsonb_build_object('items',CASE WHEN jsonb_array_length(rows)>50 THEN rows-50 ELSE rows END,
 'nextCursor',CASE WHEN jsonb_array_length(rows)>50 THEN rows->49->>'id' ELSE NULL END,
 'unreadCount',unread_count::text);
END $$;
COMMIT;
