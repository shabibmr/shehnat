import { request, requestBlob } from './client';
import type { paths } from './schema';

const base = '/api/v1/staff/investments';
type Json<T> = T extends { responses: { 200: { content: { 'application/json': infer B } } } } ? B : never;
type Sent<T> = T extends { requestBody: { content: { 'application/json': infer B } } } ? B : never;
export type InvestmentOptions = Json<paths['/api/v1/staff/investments/options']['get']>;
export type InvestmentList = Json<paths['/api/v1/staff/investments']['get']>;
export type InvestmentDetail = Json<paths['/api/v1/staff/investments/{id}']['get']>;
export type InvestmentStatus = InvestmentDetail['status'];
const path = (id: string) => `${base}/${encodeURIComponent(id)}`;

export const investmentOptions = (investor: string | null) =>
  request<InvestmentOptions>('GET', `${base}/options${investor ? `?${new URLSearchParams({ investor })}` : ''}`);
export const uploadConsent = (body: Sent<paths['/api/v1/staff/investments/consent']['post']>) =>
  request<{ documentVersionId: string }>('POST', `${base}/consent`, body);
export const recordInvestment = (body: Sent<paths['/api/v1/staff/investments']['post']>, key: string) =>
  request<{ id: string }>('POST', base, body, key);
export const investmentList = (status: InvestmentStatus, after: string | null) =>
  request<InvestmentList>('GET', `${base}?${new URLSearchParams(after ? { status, after } : { status })}`);
export const investmentDetail = (id: string) => request<InvestmentDetail>('GET', path(id));
export const investmentConsent = (id: string) => requestBlob(`${path(id)}/consent`);
export const decideInvestment = (id: string, body: Sent<paths['/api/v1/staff/investments/{id}/decision']['post']>) =>
  request<{ id: string }>('POST', `${path(id)}/decision`, body);
