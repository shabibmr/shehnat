import { request } from './client';
import type { paths } from './schema';

type Base = '/api/v1/staff/broker-registrations';
type Ok<P extends Base | `${Base}/{id}`> = paths[P]['get']['responses'][200]['content']['application/json'];
type Body<P extends Base | `${Base}/{id}/documents` | `${Base}/{id}/submission`> = NonNullable<paths[P]['post']['requestBody']>['content']['application/json'];
export type BrokerRegistrations = Ok<Base>;
export type BrokerRegistration = Ok<`${Base}/{id}`>;
export type BrokerSubmission = Body<`${Base}/{id}/submission`>;

const root: Base = '/api/v1/staff/broker-registrations';
const one = (id: string, part = '') => `${root}/${encodeURIComponent(id)}${part}`;
export const brokerRegistrations = (cursor: string | null) => request<BrokerRegistrations>('GET', cursor ? `${root}?${new URLSearchParams({ cursor })}` : root);
export const brokerRegistration = (id: string) => request<BrokerRegistration>('GET', one(id));
export const createBroker = (body: Body<Base>) => request<{ partyId: string }>('POST', root, body);
export const startBrokerRegistration = (id: string) => request<{ partyId: string }>('POST', one(id));
export const uploadBrokerDocument = (id: string, body: Body<`${Base}/{id}/documents`>) => request<{ documentVersionId: string }>('POST', one(id, '/documents'), body);
export const submitBrokerRegistration = (id: string, body: BrokerSubmission) => request<{ approvalRequestId: string }>('POST', one(id, '/submission'), body);
