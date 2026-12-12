import { describe, expect, it } from 'vitest';
import { validatePreview } from './evidencePreview';
const make = (mime: string, bytes: number[]) => new Blob([new Uint8Array(bytes)], {type:mime});
describe('private evidence preview validation', () => {
  it('accepts only matching supported signatures', async () => {
    for (const [mime, bytes] of [
      ['application/pdf', [37,80,68,70,45]],
      ['image/jpeg', [255,216,255]],
      ['image/png', [137,80,78,71,13,10,26,10]],
    ] as const) {
      const blob = make(mime, [...bytes]);
      await expect(validatePreview(blob,mime)).resolves.toBe(blob);
    }
  });
  it('rejects mismatched types, unsupported content, wrong signatures, empty and oversized responses', async () => {
    await expect(validatePreview(make('text/html',[37,80,68,70,45]),'text/html')).rejects.toThrow();
    await expect(validatePreview(make('application/pdf',[37,80,68,70,45]),'image/png')).rejects.toThrow();
    await expect(validatePreview(make('image/png',[60,104,116,109,108]),'image/png')).rejects.toThrow();
    await expect(validatePreview(make('image/jpeg',[]),'image/jpeg')).rejects.toThrow();
    await expect(validatePreview(new Blob([new Uint8Array(5242881)],{type:'image/jpeg'}),'image/jpeg')).rejects.toThrow();
  });
});
