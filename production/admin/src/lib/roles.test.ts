import { describe, expect, it } from 'vitest';
import { permissionLabel, roleLabel, toggleTick } from './roles';

describe('custom role ticks', () => {
  it('adds what a tick needs, all the way down', () =>
    expect(toggleTick([], 'listing.approve', true)).toEqual(['application.review', 'listing.review', 'listing.approve']));
  it('removes what depended on an unticked one and leaves the rest', () => {
    expect(toggleTick(['application.review', 'application.approve', 'listing.review', 'listing.approve', 'bank.verify'], 'application.review', false)).toEqual(['bank.verify']);
    expect(toggleTick(['application.review', 'listing.review', 'listing.approve'], 'listing.review', false)).toEqual(['application.review']);
  });
  it('names built-in roles from their code and custom roles as typed', () => {
    expect(roleLabel({ code: 'finance', name: 'finance', system: true })).toBe('Finance');
    expect(roleLabel({ code: 'custom_1', name: 'junior reviewer' })).toBe('junior reviewer');
    expect(permissionLabel('shipment.operate')).toBe('Shipment operations');
  });
});
