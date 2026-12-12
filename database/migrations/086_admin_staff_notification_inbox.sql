BEGIN;
-- Align with PR 72 / migration 071: use existing notifications and read_at.
-- No duplicate table, shared index, raw payload or external delivery.
CREATE FUNCTION public.staff_notification_inbox(p_actor uuid,p_before uuid,p_unread boolean)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE rows jsonb; unread_count bigint;
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.users WHERE id=p_actor AND status='active' AND account_type='staff') THEN RAISE EXCEPTION 'staff required' USING ERRCODE='42501'; END IF;
 IF p_unread IS NULL THEN RAISE EXCEPTION 'invalid filter' USING ERRCODE='22023'; END IF;
 SELECT count(*) INTO unread_count FROM public.notifications WHERE recipient_user_id=p_actor AND channel='in_app' AND status='delivered' AND read_at IS NULL;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.id DESC),'[]'::jsonb) INTO rows FROM (
 SELECT n.id,n.created_at,n.delivered_at,n.read_at,CASE WHEN n.template_code='staff.approval.assigned' THEN 'approval_assigned' ELSE 'generic' END AS kind FROM public.notifications n
 WHERE n.recipient_user_id=p_actor AND n.channel='in_app' AND n.status='delivered'
 AND (NOT p_unread OR n.read_at IS NULL) AND (p_before IS NULL OR n.id<p_before)
 ORDER BY n.id DESC LIMIT 51) q;
 RETURN jsonb_build_object('items',CASE WHEN jsonb_array_length(rows)>50 THEN rows-50 ELSE rows END,
 'nextCursor',CASE WHEN jsonb_array_length(rows)>50 THEN rows->49->>'id' ELSE NULL END,'unreadCount',unread_count::text);
END $$;
CREATE FUNCTION public.staff_notification_read(p_actor uuid,p_id uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE marked timestamptz;
BEGIN
 -- Lock the recipient account against concurrent suspension.
 PERFORM 1 FROM public.users WHERE id=p_actor AND status='active' AND account_type='staff' FOR SHARE;
 IF NOT FOUND THEN RAISE EXCEPTION 'staff required' USING ERRCODE='42501'; END IF;
 UPDATE public.notifications SET read_at=coalesce(read_at,now())
 WHERE id=p_id AND recipient_user_id=p_actor AND channel='in_app' AND status='delivered'
 RETURNING read_at INTO marked;
 IF NOT FOUND THEN RAISE EXCEPTION 'not found' USING ERRCODE='P0002'; END IF;
 RETURN jsonb_build_object('id',p_id,'readAt',marked);
END $$;
REVOKE ALL ON FUNCTION public.staff_notification_inbox(uuid,uuid,boolean),public.staff_notification_read(uuid,uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.staff_notification_inbox(uuid,uuid,boolean),public.staff_notification_read(uuid,uuid) TO shehnat_api_staff_review;

-- The existing apply_approval_action trigger runs first (alphabetical ordering).
-- Notify only the actual active staff recipient of a successfully applied assignment.
CREATE FUNCTION public.staff_notify_approval_assignment() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF NEW.action='assign' AND NEW.assignee_id IS NOT NULL
 AND EXISTS(SELECT 1 FROM public.approval_requests r JOIN public.users u ON u.id=r.assigned_to
 WHERE r.id=NEW.request_id AND r.status='pending' AND r.assigned_to=NEW.assignee_id
 AND u.account_type='staff' AND u.status='active') THEN
  INSERT INTO public.notifications(recipient_user_id,channel,template_code,payload,dedupe_key,status,delivered_at)
  VALUES(NEW.assignee_id,'in_app','staff.approval.assigned','{}'::jsonb,'staff:approval-assignment:'||NEW.id::text,'delivered',now())
  ON CONFLICT(dedupe_key) DO NOTHING;
 END IF;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.staff_notify_approval_assignment() FROM PUBLIC;
CREATE TRIGGER zz_staff_notify_approval_assignment AFTER INSERT ON public.approval_actions
FOR EACH ROW WHEN (NEW.action='assign') EXECUTE FUNCTION public.staff_notify_approval_assignment();
COMMIT;
