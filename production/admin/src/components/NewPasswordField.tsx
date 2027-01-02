import { useState } from 'react';

/** A new password, with a way to check what was typed because it is never shown again. */
export function NewPasswordField({ label, value, disabled, onChange }: { label: string; value: string; disabled?: boolean; onChange: (value: string) => void }) {
  const [shown, setShown] = useState(false);
  return (
    <div>
      <label className="field">
        <span className="label">{label} (at least 12 characters)</span>
        <input type={shown ? 'text' : 'password'} required autoComplete="new-password" spellCheck={false} value={value} minLength={12} maxLength={128} disabled={disabled} onChange={(e) => onChange(e.target.value)} />
      </label>
      <label className="checkbox">
        <input type="checkbox" checked={shown} onChange={(e) => setShown(e.target.checked)} />
        Show password
      </label>
    </div>
  );
}
