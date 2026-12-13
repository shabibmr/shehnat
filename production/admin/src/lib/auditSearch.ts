import type {AuditFilters} from '../api/auditInbox';
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
function utcDay(day:string):string|null {
 if(!day)return '';
 if(!/^\d{4}-\d{2}-\d{2}$/.test(day))return null;
 const iso=day+'T00:00:00.000Z',ms=Date.parse(iso);
 return Number.isFinite(ms)&&new Date(ms).toISOString()===iso?day+'T00:00:00Z':null;
}
export function normalizeAuditFilters(draft:AuditFilters):AuditFilters|null {
 const action=draft.action.trim(),entityType=draft.entityType.trim(),entityId=draft.entityId.trim();
 const from=utcDay(draft.from),to=utcDay(draft.to);
 if(action.length>200||entityType.length>100||(entityId&&!uuid.test(entityId))||from===null||to===null||(from&&to&&from>=to))return null;
 return {action,entityType,entityId,from,to};
}
export function canExportAuditInterval(filters:AuditFilters):boolean {
 if(!filters.from||!filters.to)return false;
 const duration=Date.parse(filters.to)-Date.parse(filters.from);
 return Number.isFinite(duration)&&duration>0&&duration<=31*86400000;
}
