import { useState } from 'react';
import { useMutation, useQueryClient } from '@tanstack/react-query';
import { useNavigate } from 'react-router';
import { createBroker } from '../api/brokerRegistrations';
import { createInvestor } from '../api/investors';
import { useMe } from '../auth/auth';
import { Card, Empty, ErrorNote, Page } from '../components/ui';

/** A Deal Broker starts as the same customer account, plus an open trading registration. */
export function InvestorCreatePage({ broker = false }: { broker?: boolean }) {
  const noun = broker ? 'Deal Broker' : 'investor', title = `Create ${noun}`;
  const me = useMe();
  const qc = useQueryClient();
  const navigate = useNavigate();
  const [form, setForm] = useState({ email: '', again: '', firstName: '', displayName: '' });
  const create = useMutation({
    mutationFn: () => (broker ? createBroker : createInvestor)({ email: form.email.trim(), firstName: form.firstName.trim(), displayName: form.displayName.trim() }),
    onSuccess: async ({ partyId }) => {
      await qc.invalidateQueries({ queryKey: ['investors'] });
      await qc.invalidateQueries({ queryKey: ['investor-hub'] });
      void navigate(broker ? `/brokers/registrations/${partyId}` : `/investors/${partyId}/kyc`);
    },
  });
  if (!me.permissions.includes('application.review')) return <Page title={title}><Empty>You do not have permission to create {broker ? 'a Deal Broker' : 'an investor'}.</Empty></Page>;
  const same = form.email.trim().toLowerCase() === form.again.trim().toLowerCase();
  const ready = same && form.email.trim() && form.firstName.trim() && form.displayName.trim();
  const field = (key: keyof typeof form, label: string, type: string, maxLength: number) => (
    <label className="field">
      <span className="label">{label}</span>
      <input type={type} required autoComplete="off" value={form[key]} maxLength={maxLength} onChange={(e) => setForm({ ...form, [key]: e.target.value })} />
    </label>
  );
  return (
    <Page title={title}>
      <p className="muted">
        The account is linked when the {noun} first signs in to the {broker ? 'Deal Broker' : 'Investor'} app with this email and it is verified. No email is sent, so tell them yourself.
      </p>
      <Card>
        <form
          className="card-form"
          onSubmit={(e) => {
            e.preventDefault();
            if (ready && !create.isPending) create.mutate();
          }}
        >
          <div className="grid-2">
            {field('firstName', 'Legal first name', 'text', 100)}
            {field('displayName', 'Full name to show', 'text', 200)}
            {field('email', 'Email', 'email', 254)}
            {field('again', 'Email again', 'email', 254)}
          </div>
          {form.again && !same && <p role="alert" className="error-text">The two emails are different.</p>}
          <p className="muted">Check the email carefully: whoever signs in with it sees the KYC details and file names you prepare.</p>
          {create.error && <ErrorNote error={create.error} />}
          <button type="submit" className="btn btn-primary" disabled={!ready || create.isPending}>{create.isPending ? 'Creating…' : title}</button>
        </form>
      </Card>
    </Page>
  );
}
