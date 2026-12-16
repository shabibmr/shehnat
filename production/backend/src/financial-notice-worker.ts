import type {Pool} from 'pg';
import {dispatchClaimedNotice} from './domain-notice-worker.js';
export function dispatchFinancialNotice(pool:Pick<Pool,'query'>,signal?:AbortSignal){return dispatchClaimedNotice(pool,'financial',signal)}
