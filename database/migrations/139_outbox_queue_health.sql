BEGIN;
-- Candidate 139: bounded, fixed-family aggregate diagnostics only. No raw table grants.
CREATE FUNCTION public.outbox_queue_health() RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
 WITH sample AS (SELECT statement_timestamp() AS at),
 classified AS (
  SELECT CASE
   WHEN e.aggregate_type='application' AND e.event_type IN ('kyc.approved','kyc.rejected','kyc.returned','manager.approved','manager.rejected','manager.returned','registration.reopened') THEN 'registration'
   WHEN (e.aggregate_type='application' AND e.event_type IN ('kyc.submitted','manager.submitted')) OR (e.aggregate_type='listing' AND e.event_type IN ('listing.approved','listing.review_closed')) THEN 'local'
   WHEN (e.aggregate_type='listing' AND e.event_type IN ('listing.funded','listing.withdrawn')) OR (e.aggregate_type='expense_overrun' AND e.event_type IN ('overrun.approve','overrun.reject','overrun.cancel','overrun.execute')) OR (e.aggregate_type='sale_proceeds_utilization' AND e.event_type IN ('proceeds.approve','proceeds.reject','proceeds.cancel','proceeds.consumed')) THEN 'financial'
   WHEN (e.aggregate_type='shipment_execution_history' AND e.event_type IN ('shipment.activate','shipment.start','shipment.complete','shipment.verify')) OR (e.aggregate_type='shipment_expense' AND e.event_type IN ('expense.proposed','expense.approved','expense.rejected','expense.closed')) OR (e.aggregate_type='withdrawal' AND e.event_type IN ('withdrawal.pending','withdrawal.review','withdrawal.approved','withdrawal.rejected')) OR (e.aggregate_type='contribution_refund' AND e.event_type='contribution.refunded') OR (e.aggregate_type='shipment_change_event' AND e.event_type IN ('shipment.amendment_applied','shipment.delay_reported','shipment.delay_resolved')) THEN 'domain'
   ELSE 'unhandled' END AS family,
   e.status,e.created_at,
   CASE WHEN e.status='dead' THEN 'dead'
        WHEN e.status='processing' AND e.lease_until>s.at THEN 'leased'
        WHEN e.attempt_count>=8 THEN 'exhausted'
        WHEN e.status='processing' OR e.available_at<=s.at THEN 'ready'
        ELSE 'delayed' END AS queue_state
  FROM public.outbox_events e CROSS JOIN sample s WHERE e.status<>'published'
 ), families(name,ordinal) AS (VALUES ('registration',1),('local',2),('financial',3),('domain',4),('unhandled',5)),
 counts AS (
  SELECT f.name,f.ordinal,count(c.family) FILTER (WHERE c.queue_state<>'dead') AS backlog,
   count(c.family) FILTER (WHERE c.queue_state='ready') AS ready,
   count(c.family) FILTER (WHERE c.queue_state='delayed') AS delayed,
   count(c.family) FILTER (WHERE c.queue_state='leased') AS leased,
   count(c.family) FILTER (WHERE c.queue_state='exhausted') AS exhausted,
   count(c.family) FILTER (WHERE c.queue_state='dead') AS dead,
   floor(greatest(0,extract(epoch FROM (s.at-min(c.created_at) FILTER (WHERE c.queue_state<>'dead')))*1000)) AS age_ms
  FROM families f CROSS JOIN sample s LEFT JOIN classified c ON c.family=f.name GROUP BY f.name,f.ordinal,s.at
 )
 SELECT jsonb_build_object('sampledAt',s.at,'families',(SELECT jsonb_agg(jsonb_build_object(
  'family',name,'backlog',backlog::text,'ready',ready::text,'delayed',delayed::text,'leased',leased::text,
  'exhausted',exhausted::text,'dead',dead::text,'oldestBacklogAgeMs',CASE WHEN backlog=0 THEN NULL ELSE age_ms::text END
 ) ORDER BY ordinal) FROM counts)) FROM sample s;
$$;
REVOKE ALL ON FUNCTION public.outbox_queue_health() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.outbox_queue_health() TO shehnat_outbox_worker;
COMMIT;
