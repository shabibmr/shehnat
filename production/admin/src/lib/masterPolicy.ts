import {usdToCents} from './format';
export const restrictionTypes=['registration','investment','shipment_origin','shipment_destination','banking','all'] as const;
export function validReason(reason:string){return reason.trim().length>0&&reason.trim().length<=1000;}
export function validVersion(version:unknown){return typeof version==='number'&&Number.isInteger(version)&&version>0&&version<=2147483647;}
export function validName(name:string,max:number){return name.trim().length>0&&name.trim().length<=max;}
export function validCategory(code:string,name:string,sort:string,parent:string,id?:string){return /^[a-z][a-z0-9_-]{0,29}$/.test(code)&&validName(name,100)&&/^\d{1,6}$/.test(sort)&&Number(sort)<=100000&&(!parent||parent!==id);}
export function positiveExposure(value:string){const cents=usdToCents(value);return cents&&/^[0-9]{1,18}$/.test(cents)&&BigInt(cents)>0n?cents:null;}
export function settingExposure(value:unknown){if(typeof value==='number'&&!Number.isSafeInteger(value))return null;const s=typeof value==='number'||typeof value==='string'?String(value):'';return /^[0-9]{1,18}$/.test(s)?s:null;}
export interface ProductDraft {code:string;name:string;categoryId:string;unit:string;description:string;hsCode:string;grade:string;packaging:string;netWeightKg:string;originCountryId:string;shelfLifeDays:string;storageConditions:string;certificates:string;active:boolean}
export const emptyProduct:ProductDraft={code:'',name:'',categoryId:'',unit:'',description:'',hsCode:'',grade:'',packaging:'',netWeightKg:'',originCountryId:'',shelfLifeDays:'',storageConditions:'',certificates:'',active:true};
const certificateList=(text:string)=>text.split('\n').map(line=>line.trim()).filter(Boolean);
/** The first problem with the draft, or null when it can be sent. */
export function productProblem(d:ProductDraft):string|null{
 if(!/^[a-z][a-z0-9_-]{0,29}$/.test(d.code))return 'Code: start with a small letter; then small letters, digits, - or _ (30 at most).';
 if(!validName(d.name,200))return 'Enter a name.';
 if(!d.categoryId)return 'Choose a category.';
 if(!validName(d.unit,40))return 'Enter a unit (40 characters at most).';
 if(d.hsCode.trim()&&!/^[0-9]{6,12}$/.test(d.hsCode.trim()))return 'HS code: 6 to 12 digits.';
 if(d.netWeightKg.trim()&&!/^(?=.*[1-9])[0-9]{1,9}(\.[0-9]{1,3})?$/.test(d.netWeightKg.trim()))return 'Net weight: above zero, up to three decimals.';
 const days=d.shelfLifeDays.trim();
 if(days&&(!/^[0-9]{1,4}$/.test(days)||Number(days)<1||Number(days)>3650))return 'Shelf life: 1 to 3650 days.';
 const certificates=certificateList(d.certificates);
 if(certificates.length>20||certificates.some(c=>c.length>100))return 'Certificates: 20 at most, 100 characters each.';
 return null;
}
/** Blank optional fields are left out, which clears them on the server. */
export function productFields(d:ProductDraft){
 const optional=Object.fromEntries((['description','hsCode','grade','packaging','netWeightKg','originCountryId','storageConditions'] as const).flatMap(key=>d[key].trim()?[[key,d[key].trim()]]:[]));
 return {...optional,code:d.code,name:d.name.trim(),categoryId:d.categoryId,unit:d.unit.trim(),active:d.active,certificates:certificateList(d.certificates),...(d.shelfLifeDays.trim()?{shelfLifeDays:Number(d.shelfLifeDays)}:{})};
}
export interface UnitDraft {code:string;name:string;active:boolean}
export const emptyUnit:UnitDraft={code:'',name:'',active:true};
export function unitProblem(d:UnitDraft):string|null{
 if(!/^[a-z][a-z0-9_-]{0,29}$/.test(d.code))return 'Code: start with a small letter; then small letters, digits, - or _ (30 at most).';
 return validName(d.name,40)?null:'Enter a name (40 characters at most).';
}
export interface PortDraft {code:string;name:string;countryId:string;active:boolean}
export const emptyPort:PortDraft={code:'',name:'',countryId:'',active:true};
export function portProblem(d:PortDraft):string|null{
 if(!/^[A-Z]{2}[A-Z2-9]{3}$/.test(d.code))return 'Code: the five-character UN/LOCODE in capitals, for example INMUN.';
 if(!validName(d.name,100))return 'Enter a name.';
 return d.countryId?null:'Choose a country.';
}
export interface CountryDraft {iso2:string;iso3:string;name:string;phoneCode:string;active:boolean}
export const emptyCountry:CountryDraft={iso2:'',iso3:'',name:'',phoneCode:'',active:true};
export function countryProblem(d:CountryDraft):string|null{
 if(!/^[A-Z]{2}$/.test(d.iso2)||!/^[A-Z]{3}$/.test(d.iso3))return 'Codes: the two-letter and three-letter ISO codes in capitals, for example AE and ARE.';
 if(!validName(d.name,150))return 'Enter a name.';
 return !d.phoneCode.trim()||/^\+[0-9]{1,4}(-[0-9]{1,4})?$/.test(d.phoneCode.trim())?null:'Phone code: + and digits, for example +971.';
}
export interface CurrencyDraft {code:string;name:string;symbol:string;minorUnits:string;active:boolean}
export const emptyCurrency:CurrencyDraft={code:'',name:'',symbol:'',minorUnits:'2',active:true};
export function currencyProblem(d:CurrencyDraft):string|null{
 if(!/^[A-Z]{3}$/.test(d.code))return 'Code: the three-letter ISO 4217 code in capitals, for example AED.';
 if(!validName(d.name,100))return 'Enter a name.';
 if(d.symbol.trim().length>8)return 'Symbol: 8 characters at most.';
 return /^[0-4]$/.test(d.minorUnits)?null:'Decimal places: 0 to 4.';
}
