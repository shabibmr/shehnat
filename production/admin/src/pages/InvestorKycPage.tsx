import { useRef, useState } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { Link, useParams } from 'react-router';
import { captureApiSession } from '../api/client';
import { api } from '../api/endpoints';
import { kycPreparation, saveKycDetails, uploadKycDocument, type KycDetails, type KycPreparation } from '../api/investors';
import { useMe } from '../auth/auth';
import { Card, Empty, ErrorNote, Loading, Page } from '../components/ui';
import { base64, isProofType, validProof } from '../lib/proofFile';

const closed: Record<string, string> = {
  under_review: 'This investor’s KYC is being reviewed, so nothing can be added now.',
  rejected: 'This investor’s KYC was rejected. The owner must reopen it first.',
  renewals_off: 'This investor is approved, and KYC renewals are not switched on yet.',
  inactive: 'This account is not active.',
};

type Form = Record<'firstName' | 'lastName' | 'dateOfBirth' | 'nationalityId' | 'residenceId' | 'occupation' | 'sourceOfFunds' | 'mobile' | 'line1' | 'line2' | 'city' | 'region' | 'postalCode', string>;

/** Empty answers are left out, so the investor fills them in. */
export function detailsBody(form: Form, version: number): KycDetails {
  const { line1, line2, city, region, postalCode, ...rest } = Object.fromEntries(
    Object.entries(form).map(([k, v]) => [k, v.trim() || undefined]),
  ) as Partial<Form>;
  const address = { line1, line2, city, region, postalCode };
  return { version, ...rest, ...(Object.values(address).some(Boolean) ? { address } : {}) } as KycDetails;
}

function Details({ id, data }: { id: string; data: KycPreparation & { details: NonNullable<KycPreparation['details']> } }) {
  const qc = useQueryClient();
  const d = data.details;
  const countries = useQuery({ queryKey: ['countries'], queryFn: api.countries, retry: false });
  const [form, setForm] = useState<Form>({
    firstName: d.firstName, lastName: d.lastName ?? '', dateOfBirth: d.dateOfBirth ?? '', nationalityId: d.nationalityId ?? '', residenceId: d.residenceId ?? '',
    occupation: d.occupation ?? '', sourceOfFunds: d.sourceOfFunds ?? '', mobile: d.mobile ?? '',
    line1: d.address?.line1 ?? '', line2: d.address?.line2 ?? '', city: d.address?.city ?? '', region: d.address?.region ?? '', postalCode: d.address?.postalCode ?? '',
  });
  const save = useMutation({
    mutationFn: () => saveKycDetails(id, detailsBody(form, data.version)),
    onSuccess: async () => {
      await qc.invalidateQueries({ queryKey: ['kyc-preparation'] });
      await qc.invalidateQueries({ queryKey: ['investor'] });
    },
  });
  const set = (key: keyof Form, value: string) => {
    save.reset();
    setForm({ ...form, [key]: value });
  };
  const text = (key: keyof Form, label: string, maxLength: number, extra: { type?: string; pattern?: string; title?: string; required?: boolean } = {}) => (
    <label className="field">
      <span className="label">{label}</span>
      <input autoComplete="off" maxLength={maxLength} value={form[key]} onChange={(e) => set(key, e.target.value)} {...extra} />
    </label>
  );
  const country = (key: 'nationalityId' | 'residenceId', label: string, required = false) => (
    <label className="field">
      <span className="label">{label}</span>
      <select value={form[key]} required={required} onChange={(e) => set(key, e.target.value)}>
        <option value="">Left for the investor</option>
        {countries.data?.items.map((c) => <option key={c.id} value={c.id}>{c.name}</option>)}
      </select>
    </label>
  );
  const hasAddress = [form.line1, form.line2, form.city, form.region, form.postalCode].some((v) => v.trim());
  if (countries.isPending) return <Loading />;
  if (countries.error) return <ErrorNote error={countries.error} />;
  return (
    <Card title="Details">
      <p className="muted">Fill in what you know. The investor sees it in the app, can correct it, and adds the ID number and expiry date.</p>
      <form
        className="card-form"
        onSubmit={(e) => {
          e.preventDefault();
          if (!save.isPending) save.mutate();
        }}
      >
        <div className="grid-2">
          {text('firstName', 'Legal first name', 100, { required: true })}
          {text('lastName', 'Legal last name', 100)}
          {text('dateOfBirth', 'Date of birth', 10, { type: 'date' })}
          {text('mobile', 'Mobile, with country code', 16, { type: 'tel', pattern: '[+][1-9][0-9]{7,14}', title: 'For example +971500000000' })}
          {country('nationalityId', 'Nationality')}
          {country('residenceId', 'Country of residence', hasAddress)}
          {text('occupation', 'Occupation', 200)}
          {text('sourceOfFunds', 'Source of funds', 200)}
          {text('line1', 'Address line 1', 250, { required: hasAddress })}
          {text('line2', 'Address line 2', 250)}
          {text('city', 'City', 100, { required: hasAddress })}
          {text('region', 'State or region', 100)}
          {text('postalCode', 'Postal code', 20)}
        </div>
        {save.error && <ErrorNote error={save.error} />}
        {save.isSuccess && <p role="status">Details saved.</p>}
        <button type="submit" className="btn btn-primary" disabled={save.isPending}>{save.isPending ? 'Saving…' : 'Save details'}</button>
      </form>
    </Card>
  );
}

const kinds = { photo_id: 'Photo ID', proof_of_address: 'Proof of address' } as const;

function Upload({ id, renewal }: { id: string; renewal: boolean }) {
  const qc = useQueryClient();
  const input = useRef<HTMLInputElement>(null);
  const [kind, setKind] = useState<keyof typeof kinds>('photo_id');
  const [file, setFile] = useState<File | null>(null);
  const [done, setDone] = useState<string[]>([]);
  const upload = useMutation({
    mutationFn: async (chosen: File) => {
      const ensure = captureApiSession();
      const data = await base64(chosen);
      ensure();
      if (!isProofType(chosen.type)) throw new Error('file type');
      await uploadKycDocument(id, { documentType: kind, mimeType: chosen.type, filename: chosen.name.slice(-200), base64: data });
      return `${kinds[kind]}: ${chosen.name}`;
    },
    onSuccess: async (label) => {
      setDone((all) => [...all, label]);
      setFile(null);
      if (input.current) input.current.value = '';
      await qc.invalidateQueries({ queryKey: ['investor'] });
    },
  });
  return (
    <Card title="Documents">
      <p className="muted">
        {renewal ? 'Upload the new ID and a recent proof of address for the renewal.' : 'Upload a photo ID and a recent proof of address.'} PDF, JPEG or PNG, up to 5 MB. Each file is scanned for viruses, and your name is recorded as the uploader.
      </p>
      <form
        className="card-form"
        onSubmit={(e) => {
          e.preventDefault();
          if (file && validProof(file) && !upload.isPending) upload.mutate(file);
        }}
      >
        <div className="grid-2">
          <label className="field">
            <span className="label">Document</span>
            <select value={kind} disabled={upload.isPending} onChange={(e) => setKind(e.target.value as keyof typeof kinds)}>
              {Object.entries(kinds).map(([value, label]) => <option key={value} value={value}>{label}</option>)}
            </select>
          </label>
          <label className="field">
            <span className="label">File</span>
            <input ref={input} type="file" accept="application/pdf,image/jpeg,image/png" disabled={upload.isPending} onChange={(e) => { upload.reset(); setFile(e.target.files?.[0] ?? null); }} />
          </label>
        </div>
        {file && !validProof(file) && <p role="alert" className="error-text">Choose a PDF, JPEG or PNG of up to 5 MB.</p>}
        {upload.error && <ErrorNote error={upload.error} />}
        {done.length > 0 && <div role="status"><p>Uploaded:</p><ul>{done.map((label, i) => <li key={i}><bdi>{label}</bdi></li>)}</ul></div>}
        <button type="submit" className="btn btn-primary" disabled={!validProof(file) || upload.isPending}>{upload.isPending ? 'Uploading…' : 'Upload'}</button>
      </form>
    </Card>
  );
}

export function InvestorKycPage() {
  const { id = '' } = useParams();
  const me = useMe();
  const allowed = me.permissions.includes('application.review');
  // Each read is audited on the server, so do not repeat it on window focus.
  const q = useQuery({ queryKey: ['kyc-preparation', me.id, id], queryFn: () => kycPreparation(id), enabled: allowed, retry: false, refetchOnWindowFocus: false });
  if (!allowed) return <Page title="Prepare KYC"><Empty>You do not have permission to prepare KYC.</Empty></Page>;
  const data = q.data;
  const open = data?.state === 'first_kyc' || data?.state === 'renewal';
  return (
    <Page title={data ? `Prepare KYC: ${data.displayName}` : 'Prepare KYC'}>
      <p><Link to={`/investors/${id}`}>Back to the investor</Link></p>
      {q.isPending ? <Loading /> : q.error ? <ErrorNote error={q.error} /> : !data ? null : !open ? <Empty>{closed[data.state]}</Empty> : (
        <>
          <Card title="Next steps">
            <ol>
              <li>You add {data.details ? 'the details and ' : ''}the documents here. Nothing is sent for review yet.</li>
              <li>{data.signedIn ? 'The investor opens' : <>The investor signs in to the Investor app with <bdi>{data.email}</bdi>, then opens</>} identity verification, checks everything, {data.state === 'renewal' ? 'enters the new ID details' : 'accepts the terms'} and submits.</li>
              <li>A different staff member reviews it. You cannot review what you prepared.</li>
            </ol>
          </Card>
          {data.details && <Details id={id} data={{ ...data, details: data.details }} />}
          <Upload id={id} renewal={data.state === 'renewal'} />
        </>
      )}
    </Page>
  );
}
