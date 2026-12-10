// pg-compatible pool; caller supplies verified actor from trusted auth layer.
export async function transaction(pool, work) {
 const client=await pool.connect();
 try {
   await client.query('BEGIN ISOLATION LEVEL READ COMMITTED');
   const result=await work(client);
   await client.query('COMMIT');
   return result;
 } catch(e) {
   try { await client.query('ROLLBACK'); } catch {}
   throw e;
 } finally { client.release(); }
}
export async function submitListing(pool,actor,listingId,expectedVersion){
 if(!actor?.userId||!Number.isSafeInteger(expectedVersion)||expectedVersion<1)throw new Error('invalid command');
 return transaction(pool,async c=>{
   const r=await c.query('SELECT public.trade_submit_draft($1,$2,$3) AS version',[listingId,actor.userId,expectedVersion]);
   return r.rows[0];
 });
}
// Ledger only available to separately reviewed trusted domain adapters.
// This helper is intentionally not exported as a generic HTTP operation.
