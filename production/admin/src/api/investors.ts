import { request } from './client';
import type { paths } from './schema';

type Ok<P extends '/api/v1/staff/investors' | '/api/v1/staff/investors/hub' | '/api/v1/staff/investors/{id}'> =
  paths[P]['get']['responses'][200]['content']['application/json'];
export type InvestorHub = Ok<'/api/v1/staff/investors/hub'>;
export type InvestorPage = Ok<'/api/v1/staff/investors'>;
export type InvestorProfile = Ok<'/api/v1/staff/investors/{id}'>;

type Path = '/api/v1/staff/investors/{id}/kyc-preparation' | '/api/v1/staff/investors/{id}/kyc-details' | '/api/v1/staff/investors/{id}/kyc-documents';
type Body<P extends Path | '/api/v1/staff/investors'> = paths[P] extends { post: { requestBody: { content: { 'application/json': infer B } } } } ? B : never;
export type KycPreparation = paths['/api/v1/staff/investors/{id}/kyc-preparation']['get']['responses'][200]['content']['application/json'];
export type KycDetails = Body<'/api/v1/staff/investors/{id}/kyc-details'>;

const root = '/api/v1/staff/investors';
export const investorFilters = {
  status: ['active', 'suspended', 'closed'],
  kyc: ['not_submitted', 'pending', 'approved', 'returned', 'rejected', 'expired'],
  expiry: ['expiring', 'expired'],
} as const;

/** Keeps only the filters the server accepts, so an edited URL cannot cause a bad request. */
export function investorQuery(params: URLSearchParams): URLSearchParams {
  const query = new URLSearchParams();
  const search = params.get('search')?.trim().slice(0, 200);
  if (search) query.set('search', search);
  for (const [key, allowed] of Object.entries(investorFilters)) {
    const value = params.get(key);
    if (value && (allowed as readonly string[]).includes(value)) query.set(key, value);
  }
  return query;
}

export const investorHub = () => request<InvestorHub>('GET', `${root}/hub`);
export const investorProfile = (id: string) => request<InvestorProfile>('GET', `${root}/${encodeURIComponent(id)}`);
export function investorDirectory(filters: string, cursor: string | null) {
  const query = new URLSearchParams(filters);
  if (cursor) query.set('cursor', cursor);
  return request<InvestorPage>('GET', `${root}?${query}`);
}
export const createInvestor = (body: Body<'/api/v1/staff/investors'>) => request<{ partyId: string }>('POST', root, body);
const kyc = (id: string, part: string) => `${root}/${encodeURIComponent(id)}/kyc-${part}`;
export const kycPreparation = (id: string) => request<KycPreparation>('GET', kyc(id, 'preparation'));
export const saveKycDetails = (id: string, body: KycDetails) => request<{ version: number }>('POST', kyc(id, 'details'), body);
export const uploadKycDocument = (id: string, body: Body<'/api/v1/staff/investors/{id}/kyc-documents'>) =>
  request<{ documentVersionId: string }>('POST', kyc(id, 'documents'), body);

type Money<P extends 'investments' | 'wallet' | 'transactions' | 'transactions/{transactionId}' | 'statement'> =
  paths[`/api/v1/staff/investors/{id}/${P}`]['get']['responses'][200]['content']['application/json'];
export type InvestorInvestments = Money<'investments'>;
export type InvestorWallet = Money<'wallet'>;
export type InvestorTransactions = Money<'transactions'>;
export type InvestorTransaction = Money<'transactions/{transactionId}'>;
export type InvestorStatement = Money<'statement'>;
export type MoneyGroup = InvestorTransactions['items'][number]['group'];
export const moneyGroups: Record<MoneyGroup, string> = {
  deposit: 'Deposits', withdrawal: 'Withdrawals', investment: 'Investments', refund: 'Refunds', payout: 'Payouts', other: 'Other',
};

const day = /^\d{4}-\d{2}-\d{2}$/;
const uuid = /^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i;
/** Keeps only the filters the server accepts, so an edited URL cannot cause a bad request. */
export function transactionQuery(params: URLSearchParams): URLSearchParams {
  const query = new URLSearchParams();
  for (const key of ['from', 'to']) if (day.test(params.get(key) ?? '')) query.set(key, params.get(key)!);
  const group = params.get('group');
  if (group && Object.hasOwn(moneyGroups, group)) query.set('group', group);
  if (uuid.test(params.get('listing') ?? '')) query.set('listing', params.get('listing')!);
  return query;
}

const money = (id: string, part: string) => `${root}/${encodeURIComponent(id)}/${part}`;
export const investorInvestments = (id: string) => request<InvestorInvestments>('GET', money(id, 'investments'));
export const investorWallet = (id: string) => request<InvestorWallet>('GET', money(id, 'wallet'));
export function investorTransactions(id: string, filters: string, cursor: string | null) {
  const query = new URLSearchParams(filters);
  if (cursor) query.set('cursor', cursor);
  return request<InvestorTransactions>('GET', `${money(id, 'transactions')}?${query}`);
}
export const investorTransaction = (id: string, transactionId: string) =>
  request<InvestorTransaction>('GET', money(id, `transactions/${encodeURIComponent(transactionId)}`));
export const investorStatement = (id: string, from: string, to: string) =>
  request<InvestorStatement>('GET', `${money(id, 'statement')}?${new URLSearchParams({ from, to })}`);
