import type {paths} from '../api/schema';
type Body=paths['/api/v1/staff/listing-reviews/{id}/terms-offer']['post']['requestBody']['content']['application/json'];
export function termsOfferBody(version:number,manager:string,investor:string,minimum:string,reason:string):Body|null{
 if(!Number.isSafeInteger(version)||version<1||!/^\d{2}$/.test(manager)||!/^\d{2}$/.test(investor))return null;
 const managerCapitalPct=Number(manager),investorProfitPct=Number(investor);
 if(managerCapitalPct<20||managerCapitalPct>90||investorProfitPct<40||investorProfitPct>95)return null;
 const m=/^(\d{1,8})(?:\.(\d{1,2}))?$/.exec(minimum.trim());
 if(!m)return null;
 const cents=BigInt(m[1]!)*100n+BigInt((m[2]??'').padEnd(2,'0'));
 if(cents<1n||cents>9999999999n||!reason.trim()||reason.trim().length>1000)return null;
 return {version,managerCapitalPct,investorProfitPct,minimumInvestmentCents:cents.toString(),reason:reason.trim()};
}
