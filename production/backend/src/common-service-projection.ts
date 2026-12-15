/** A02-only projection predicates: PostgreSQL text and finite calendar timestamps. */
export function validDatabaseText(value:unknown):value is string {
 if(typeof value!=='string'||value.includes('\u0000'))return false;
 // Iteration by Unicode code point preserves valid pairs; isolated UTF-16 surrogates
 // would otherwise be replaced during UTF-8 encoding before PostgreSQL receives them.
 for(const point of value){
  const cp=point.codePointAt(0)!;
  if(cp>=0xd800&&cp<=0xdfff)return false;
 }
 return true;
}
export function validDatabaseTimestamp(value:unknown):value is string {
 if(typeof value!=='string')return false;
 const match=/^(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2}):(\d{2})(?:\.\d{1,6})?(?:Z|[+-]\d{2}:\d{2})$/.exec(value);
 if(!match)return false;
 const [year,month,day,hour,minute,second]=match.slice(1,7).map(Number);
 if(year<1||month<1||month>12||day<1||hour>23||minute>59||second>59)return false;
 const leap=year%4===0&&(year%100!==0||year%400===0);
 const days=[31,leap?29:28,31,30,31,30,31,31,30,31,30,31];
 return day<=days[month-1]&&Number.isFinite(Date.parse(value));
}
