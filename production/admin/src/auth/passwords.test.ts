import { describe, expect, it } from 'vitest';
import { passwordChangeError, passwordSignInError, staffAddress, validNewPassword, validUsername } from './passwords';

describe('username sign-in', () => {
  it('maps a username to its hidden address', () => expect(staffAddress(' Ahmed.Ops ')).toBe('ahmed.ops@staff.shehnat.invalid'));
  it('accepts only the usernames the server accepts', () => {
    for (const good of ['ahmed', 'ahmed.ops', 'a1-b_c']) expect(validUsername(good)).toBe(true);
    for (const bad of ['ab', 'Ahmed', '1ahmed', 'ahmed.', 'ah..med', 'a@b.c', 'a'.repeat(31)]) expect(validUsername(bad)).toBe(false);
  });
  it('limits new passwords to 12 to 128 characters', () => {
    expect([11, 12, 128, 129].map((n) => validNewPassword('x'.repeat(n)))).toEqual([false, true, true, false]);
  });
  it('does not reveal whether a username exists', () => {
    const messages = ['auth/user-not-found', 'auth/wrong-password', 'auth/invalid-credential', 'auth/invalid-email'].map((code) => passwordSignInError({ code }));
    expect(new Set(messages).size).toBe(1);
  });
  it('never repeats a raw provider message', () => {
    expect(passwordSignInError(new Error('raw detail'))).not.toContain('raw');
    expect(passwordChangeError(new Error('raw detail'))).not.toContain('raw');
  });
});
