// Test-only adapter: hold a real COMMIT in flight, observing whether a 201
// is sent before it finishes. All SQL, auth and transaction work remain real.
export function observeDraftCommit(pool,appPath){
 let armed=false,committed=false,observed=[];
 const wrapped=new Proxy(pool,{
  get(target,key){
   if(key==='connect')return async()=>{
    const client=await target.connect();
    return new Proxy(client,{
     get(c,k){
      if(k==='query')return async(sql,...args)=>{
       if(armed&&sql==='COMMIT'){
        await new Promise(resolve=>setTimeout(resolve,100));
        const result=await c.query(sql,...args);
        committed=true;
        return result;
       }
       return c.query(sql,...args);
      };
      const value=Reflect.get(c,k,c);
      return typeof value==='function'?value.bind(c):value;
     }
    });
   };
   const value=Reflect.get(target,key,target);
   return typeof value==='function'?value.bind(target):value;
  }
 });
 return {pool:wrapped,arm(){committed=false;observed=[];armed=true},install(app){app.addHook('onSend',async(req,reply,payload)=>{if(armed&&req.method==='POST'&&req.url===appPath&&reply.statusCode===201)observed.push(committed);return payload})},finish(){armed=false;return observed}};
}
