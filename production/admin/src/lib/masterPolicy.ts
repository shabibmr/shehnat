import {usdToCents} from './format';
export const restrictionTypes=['registration','investment','shipment_origin','shipment_destination','banking','all'] as const;
export function validReason(reason:string){return reason.trim().length>0&&reason.trim().length<=1000;}
export function validVersion(version:unknown){return typeof version==='number'&&Number.isInteger(version)&&version>0&&version<=2147483647;}
export function validName(name:string,max:number){return name.trim().length>0&&name.trim().length<=max;}
export function validCategory(code:string,name:string,sort:string,parent:string,id?:string){return /^[a-z][a-z0-9_-]{0,29}$/.test(code)&&validName(name,100)&&/^\d{1,6}$/.test(sort)&&Number(sort)<=100000&&(!parent||parent!==id);}
export function positiveExposure(value:string){const cents=usdToCents(value);return cents&&/^[0-9]{1,18}$/.test(cents)&&BigInt(cents)>0n?cents:null;}
export function settingExposure(value:unknown){if(typeof value==='number'&&!Number.isSafeInteger(value))return null;const s=typeof value==='number'||typeof value==='string'?String(value):'';return /^[0-9]{1,18}$/.test(s)?s:null;}
