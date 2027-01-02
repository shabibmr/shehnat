import { request } from './client';
import type { paths } from './schema';
type Create = paths['/api/v1/staff/exports']['post'];
type Body = Create['requestBody']['content']['application/json'];
/** Writes the export to the audit log. No file is saved without this. */
export const recordExport = (body: Body) => request<Create['responses'][201]['content']['application/json']>('POST', '/api/v1/staff/exports', body);
