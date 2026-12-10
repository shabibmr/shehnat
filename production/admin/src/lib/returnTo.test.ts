import { describe, expect, it } from 'vitest';
import { safeReturnTo } from './returnTo';

describe('safeReturnTo', () => {
  it('keeps same-app paths', () => {
    expect(safeReturnTo('/kyc/123')).toBe('/kyc/123');
    expect(safeReturnTo('/listings?x=1')).toBe('/listings?x=1');
  });
  it('refuses anything that could leave the app or loop', () => {
    expect(safeReturnTo('https://evil.example')).toBe('/');
    expect(safeReturnTo('//evil.example')).toBe('/');
    expect(safeReturnTo('/\\evil.example')).toBe('/');
    expect(safeReturnTo('/callback?code=x')).toBe('/');
    expect(safeReturnTo(undefined)).toBe('/');
    expect(safeReturnTo(42)).toBe('/');
  });
});
