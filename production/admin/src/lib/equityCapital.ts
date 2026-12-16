import {usdToCents} from './format';

export type CapitalKind = 'opening_balance' | 'contribution' | 'withdrawal' | 'adjustment';
export interface CapitalForm {kind: CapitalKind; direction: 'increase' | 'decrease'; amount: string; date: string; reason: string}
export interface CapitalCommand {kind: CapitalKind; amountCents: string; effectiveDate: string; reason: string}

export const capitalKinds: {value: CapitalKind; label: string}[] = [
  {value: 'opening_balance', label: 'Opening balance'},
  {value: 'contribution', label: 'Contribution'},
  {value: 'withdrawal', label: 'Withdrawal'},
  {value: 'adjustment', label: 'Adjustment'},
];

// Turns the typed form into the exact command the API accepts, or says what is wrong.
// The sign follows the kind, so staff only ever type a positive dollar amount.
export function capitalCommand(form: CapitalForm, today: string): {command: CapitalCommand} | {error: string} {
  const cents = usdToCents(form.amount);
  if (cents === null || BigInt(cents) === 0n) return {error: 'Enter a dollar amount above zero, with at most 2 decimals.'};
  if (!/^\d{4}-\d{2}-\d{2}$/.test(form.date) || Number.isNaN(Date.parse(form.date + 'T00:00:00Z'))) return {error: 'Choose an effective date.'};
  if (form.date > today) return {error: 'The effective date cannot be in the future.'};
  const reason = form.reason.trim();
  if (reason.length === 0 || reason.length > 1000) return {error: 'Give a reason of up to 1000 characters.'};
  const negative = form.kind === 'withdrawal' || (form.kind === 'adjustment' && form.direction === 'decrease');
  return {command: {kind: form.kind, amountCents: (negative ? '-' : '') + cents, effectiveDate: form.date, reason}};
}
