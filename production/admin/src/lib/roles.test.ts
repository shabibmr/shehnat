import { describe, expect, it } from 'vitest';
import { permissionLabel, roleLabel, tickBlocked, toggleTick } from './roles';

describe('custom role ticks', () => {
  it('adds what a tick needs, all the way down', () =>
    expect(toggleTick([], 'listing.approve', true)).toEqual(['application.review', 'listing.review', 'listing.approve']));
  it('removes what depended on an unticked one and leaves the rest', () => {
    expect(toggleTick(['application.review', 'application.approve', 'listing.review', 'listing.approve', 'bank.verify'], 'application.review', false)).toEqual(['bank.verify']);
    expect(toggleTick(['application.review', 'listing.review', 'listing.approve'], 'listing.review', false)).toEqual(['application.review']);
  });
  it('keeps Manage staff apart from approving, money and Shipment ticks', () => {
    expect(tickBlocked(['application.review', 'listing.review'], 'staff.manage')).toBe(false);
    expect(tickBlocked(['treasury.manage'], 'staff.manage')).toBe(true);
    expect(tickBlocked(['staff.manage'], 'application.approve')).toBe(true);
    expect(tickBlocked(['staff.manage'], 'listing.review')).toBe(false);
    expect(tickBlocked(['bank.verify'], 'treasury.manage')).toBe(false);
  });
  it('names built-in roles from their code and custom roles as typed', () => {
    expect(roleLabel({ code: 'finance', name: 'finance', system: true })).toBe('Finance');
    expect(roleLabel({ code: 'custom_1', name: 'junior reviewer' })).toBe('junior reviewer');
    expect(permissionLabel('shipment.operate')).toBe('Shipment operations');
  });
});
