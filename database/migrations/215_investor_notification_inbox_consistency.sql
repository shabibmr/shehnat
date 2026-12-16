BEGIN;
-- Existing delivered in-app notifications only. Raw payloads, templates,
-- delivery leases and provider identifiers must never reach the client.
CREATE OR REPLACE FUNCTION public.investor_inbox(p_actor uuid,p_before uuid,p_unread boolean)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE rows jsonb; unread_count bigint;
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.users u JOIN public.parties p ON p.user_id=u.id
 WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer') THEN
 RAISE EXCEPTION 'customer required' USING ERRCODE='42501'; END IF;
 IF p_unread IS NULL THEN RAISE EXCEPTION 'invalid filter' USING ERRCODE='22023'; END IF;
 SELECT count(*) INTO unread_count FROM public.notifications
 WHERE recipient_user_id=p_actor AND channel='in_app' AND status='delivered' AND read_at IS NULL;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.id DESC),'[]'::jsonb) INTO rows
 FROM (SELECT n.id,n.created_at,n.delivered_at,n.read_at
 FROM public.notifications n WHERE n.recipient_user_id=p_actor AND n.channel='in_app'
 AND n.status='delivered' AND (NOT p_unread OR n.read_at IS NULL)
 AND (p_before IS NULL OR n.id<p_before) ORDER BY n.id DESC LIMIT 51) q;
 RETURN jsonb_build_object('items',CASE WHEN jsonb_array_length(rows)>50 THEN rows-50 ELSE rows END,
 'nextCursor',CASE WHEN jsonb_array_length(rows)>50 THEN rows->49->>'id' ELSE NULL END,
 'unreadCount',unread_count::text);
END $$;
CREATE OR REPLACE FUNCTION public.investor_notification_read(p_actor uuid,p_id uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE marked timestamptz;
BEGIN
 -- Party-first, then user SHARE NOWAIT; no new eligibility condition.
 PERFORM 1 FROM public.parties p WHERE p.user_id=p_actor FOR SHARE NOWAIT;
 IF NOT FOUND THEN RAISE EXCEPTION 'customer required' USING ERRCODE='42501'; END IF;
 PERFORM 1 FROM public.users u WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer' FOR SHARE NOWAIT;
 IF NOT FOUND THEN RAISE EXCEPTION 'customer required' USING ERRCODE='42501'; END IF;
 UPDATE public.notifications SET read_at=coalesce(read_at,now())
 WHERE id=p_id AND recipient_user_id=p_actor AND channel='in_app' AND status='delivered'
 RETURNING read_at INTO marked;
 IF NOT FOUND THEN RAISE EXCEPTION 'not found' USING ERRCODE='P0002'; END IF;
 RETURN jsonb_build_object('id',p_id,'readAt',marked);
END $$;
REVOKE ALL ON FUNCTION public.investor_inbox(uuid,uuid,boolean),public.investor_notification_read(uuid,uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.investor_inbox(uuid,uuid,boolean),public.investor_notification_read(uuid,uuid) TO shehnat_api_trade;
COMMIT;
