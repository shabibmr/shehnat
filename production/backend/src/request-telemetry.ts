import type {FastifyInstance} from 'fastify';
const methods=new Set(['GET','HEAD','POST','PUT','PATCH','DELETE','OPTIONS']);
const routePattern=/^\/[A-Za-z0-9_./:*-]{0,199}$/;
const maxRoutes=512;
const bounds=[10,50,100,250,500,1000,5000,15000] as const;
type Series={count:number;errors:number;clientErrors:number;totalMs:number;maxMs:number;buckets:number[]};
export function createRequestTelemetry(){
 const routes=new Set<string>(),series=new Map<string,Series>();
 function register(method:string,route:string){
  if(!methods.has(method)||typeof route!=='string'||!routePattern.test(route)||routes.size>=maxRoutes)return;
  routes.add(method+' '+route);
 }
 function record(method:string,route:unknown,status:number,elapsedMs:number){
  const safeMethod=methods.has(method)?method:'OTHER';
  const routeKey=typeof route==='string'&&routes.has(safeMethod+' '+route)?route:'unmatched';
  const safeStatus=Number.isInteger(status)&&status>=100&&status<=599?status:500;
  // Integer milliseconds are rounded upward so a request above a bucket boundary
  // cannot be recorded as meeting that latency threshold.
  const latencyMs=Number.isFinite(elapsedMs)&&elapsedMs>=0?Math.min(Math.ceil(elapsedMs),2147483647):0;
  const key=safeMethod+' '+routeKey;
  const value=series.get(key)??{count:0,errors:0,clientErrors:0,totalMs:0,maxMs:0,buckets:bounds.map(()=>0).concat(0)};
  value.count++;if(safeStatus>=500)value.errors++;else if(safeStatus>=400)value.clientErrors++;value.totalMs+=latencyMs;value.maxMs=Math.max(value.maxMs,latencyMs);
  const bucket=bounds.findIndex(n=>latencyMs<=n);value.buckets[bucket<0?bounds.length:bucket]++;
  series.set(key,value);
  return {method:safeMethod,route:routeKey,statusCode:safeStatus,latencyMs};
 }
 function snapshot(){return {latencyBucketUpperMs:[...bounds,null],series:[...series].sort(([a],[b])=>a<b?-1:a>b?1:0).map(([route,v])=>({route,count:v.count,errors:v.errors,clientErrors:v.clientErrors,totalMs:v.totalMs,maxMs:v.maxMs,buckets:[...v.buckets]}))}}
 return {register,record,snapshot};
}
/** Only static registered route templates are logged, never raw URL, query, headers, body or identity. */
export function registerRequestTelemetry(app:FastifyInstance){
 const metrics=createRequestTelemetry();
 app.addHook('onRoute',options=>{for(const method of Array.isArray(options.method)?options.method:[options.method])metrics.register(method,options.url)});
 app.addHook('onResponse',async(req,reply)=>{
  const event=metrics.record(req.method,req.routeOptions.url,reply.statusCode,reply.elapsedTime);
  req.log.info({event:'http_request_completed',...event},'request completed');
 });
 return metrics;
}
