// Internal journal shape validation only; no posting exposure.
export function transferLines(from,to,amountCents){
 if(typeof from!=='string'||typeof to!=='string'||from===to||typeof amountCents!=='string'||!/^\d+$/.test(amountCents)||BigInt(amountCents)<=0n||BigInt(amountCents)>9223372036854775807n)throw new Error('invalid transfer');
 return [{account_id:from,amount_cents:(-BigInt(amountCents)).toString()},{account_id:to,amount_cents:BigInt(amountCents).toString()}];
}
