// Historical decrypted snapshots are untrusted values at the display boundary.
// Preserve original data and only narrow the fields actually rendered.
export function snapshotText(value:unknown):string|undefined{
 return typeof value==='string'?value:undefined;
}
export function snapshotNumber(value:unknown):number|undefined{
 return typeof value==='number'&&Number.isFinite(value)?value:undefined;
}
