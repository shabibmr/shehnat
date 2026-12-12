import { describe, expect, it } from 'vitest';
import { humanize, usd, usdToCents } from './format';

describe('usd', () => {
  it('formats cents from strings, numbers and bigints', () => {
    expect(usd('123456789')).toBe('USD 1,234,567.89');
    expect(usd(5)).toBe('USD 0.05');
    expect(usd(-150n)).toBe('-USD 1.50');
  });
  it('keeps precision beyond Number.MAX_SAFE_INTEGER', () => {
    expect(usd('900719925474099312')).toBe('USD 9,007,199,254,740,993.12');
  });
  it('shows a dash for missing or invalid values', () => {
    expect(usd(null)).toBe('—');
    expect(usd('abc')).toBe('—');
    expect(usd(1.5)).toBe('—');
    expect(usd(Number.MAX_SAFE_INTEGER+1)).toBe('—');
    expect(usd('0x10')).toBe('—');
    expect(usd(' ')).toBe('—');
  });
});

describe('usdToCents', () => {
  it('converts dollars to a cents string', () => {
    expect(usdToCents('12,500.5')).toBe('1250050');
    expect(usdToCents('10')).toBe('1000');
    expect(usdToCents('0.01')).toBe('1');
  });
  it('rejects bad input', () => {
    expect(usdToCents('1.234')).toBeNull();
    expect(usdToCents('-5')).toBeNull();
    expect(usdToCents('')).toBeNull();
    expect(usdToCents('1,2')).toBeNull();
    expect(usdToCents('1,,000')).toBeNull();
    expect(usdToCents('1.2,3')).toBeNull();
  });
});

describe('humanize', () => {
  it('turns codes into sentence case', () => {
    expect(humanize('listing_review')).toBe('Listing review');
  });
});
