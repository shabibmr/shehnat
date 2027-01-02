import { useState } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { Link, useParams } from 'react-router';
import { brokerRegistration, brokerRegistrations, submitBrokerRegistration, uploadBrokerDocument, type BrokerRegistration, type BrokerSubmission } from '../api/brokerRegistrations';
import { api } from '../api/endpoints';
import { useMe } from '../auth/auth';
import { DocumentUpload } from '../components/DocumentUpload';
import { PagedList } from '../components/PagedList';
import { Card, Empty, ErrorNote, Loading, Page, Status } from '../components/ui';
import { dateTime } from '../lib/format';

const denied = <Empty>You do not have permission to register Deal Brokers.</Empty>;

export function BrokerRegistrationsPage() {
  const allowed = useMe().permissions.includes('application.review');
  return (
    <Page title="Registrations in progress" actions={allowed && <Link className="btn btn-primary" to="/brokers/new">Create Deal Broker</Link>}>
      {!allowed ? denied : <>
        <p className="muted">Not submitted yet, or returned for correction. Submitted ones are in <Link to="/brokers/approvals">Pending approvals</Link>.</p>
        <Card>
          <PagedList
            name="broker-registrations"
            load={brokerRegistrations}
            empty="No registrations in progress."
            head={['Name', 'Email', 'Signed in', 'Identity check', 'Registration', 'Started']}
            row={(r) => <>
              <td className="deal-name"><Link to={`/brokers/registrations/${r.partyId}`}><bdi>{r.displayName}</bdi></Link></td>
              <td><bdi>{r.email}</bdi></td><td>{r.signedIn ? 'Yes' : 'Not yet'}</td>
              <td><Status value={r.kycStatus} /></td><td><Status value={r.status} /></td><td>{dateTime(r.startedAt)}</td>
            </>}
          />
        </Card>
      </>}
    </Page>
  );
}

const kinds = { trading_profile: 'Trading evidence', trade_licence: 'Trade licence', broker_agreement: 'Signed agreement' } as const;
type Kind = keyof typeof kinds;
const closed: Record<string, string> = {
  submitted: 'This registration is waiting for review.',
  under_review: 'This registration is being reviewed.',
  approved: 'This registration is approved.',
  rejected: 'This registration was rejected. The owner must reopen it first.',
  withdrawn: 'This registration was withdrawn.',
};

type Form = Record<'traderType' | 'tradingName' | 'registrationCountryId' | 'registrationNumber' | 'activities' | 'yearsOfExperience' | 'previousShipmentCount', string>;
/** The server lists the newest file first; that one is sent. */
const newest = (data: BrokerRegistration, kind: Kind) => data.documents.find((d) => d.documentType === kind);

/** What is sent, or null while something required is missing. */
export function submissionBody(form: Form, data: BrokerRegistration): BrokerSubmission | null {
  const text = Object.fromEntries(Object.entries(form).map(([k, v]) => [k, v.trim()])) as Form;
  const business = text.traderType === 'business';
  const trading = newest(data, 'trading_profile'), licence = newest(data, 'trade_licence'), agreement = newest(data, 'broker_agreement');
  const whole = (v: string, max: number) => /^\d{1,6}$/.test(v) && Number(v) <= max;
  if (!trading || !agreement || !text.tradingName || !text.registrationCountryId || !text.activities || !whole(text.yearsOfExperience, 100) || !whole(text.previousShipmentCount, 100000)
    || !(business ? licence && text.registrationNumber : text.traderType === 'individual')) return null;
  return {
    version: data.version, traderType: business ? 'business' : 'individual', tradingName: text.tradingName, registrationCountryId: text.registrationCountryId,
    ...(text.registrationNumber ? { registrationNumber: text.registrationNumber } : {}), activities: text.activities,
    yearsOfExperience: Number(text.yearsOfExperience), previousShipmentCount: Number(text.previousShipmentCount),
    documentVersionId: trading.documentVersionId, ...(business && licence ? { licenceVersionId: licence.documentVersionId } : {}), agreementVersionId: agreement.documentVersionId, acknowledged: true,
  };
}

function Trading({ id, data }: { id: string; data: BrokerRegistration }) {
  const qc = useQueryClient();
  const countries = useQuery({ queryKey: ['countries'], queryFn: api.countries, retry: false });
  const last = data.submitted;
  const [form, setForm] = useState<Form>({
    traderType: last?.traderType ?? '', tradingName: last?.tradingName ?? '', registrationCountryId: last?.registrationCountryId ?? '', registrationNumber: last?.registrationNumber ?? '',
    activities: last?.activities ?? '', yearsOfExperience: last ? String(last.yearsOfExperience) : '', previousShipmentCount: last ? String(last.previousShipmentCount) : '',
  });
  const [confirmed, setConfirmed] = useState(false);
  const submit = useMutation({
    mutationFn: (body: BrokerSubmission) => submitBrokerRegistration(id, body),
    onSuccess: async () => {
      await qc.invalidateQueries({ queryKey: ['broker-registration'] });
      await qc.invalidateQueries({ queryKey: ['approvals'] });
    },
  });
  if (countries.isPending) return <Loading />;
  if (countries.error) return <ErrorNote error={countries.error} />;
  const body = submissionBody(form, data);
  const approved = data.kycStatus === 'approved';
  const business = form.traderType === 'business';
  const set = (key: keyof Form, value: string) => { submit.reset(); setForm({ ...form, [key]: value }); };
  const text = (key: keyof Form, label: string, maxLength: number, extra: { required?: boolean; inputMode?: 'numeric'; pattern?: string } = { required: true }) => (
    <label className="field">
      <span className="label">{label}</span>
      <input autoComplete="off" maxLength={maxLength} value={form[key]} onChange={(e) => set(key, e.target.value)} {...extra} />
    </label>
  );
  const number = { required: true, inputMode: 'numeric', pattern: '[0-9]+' } as const;
  return (
    <Card title="Trading details">
      <form
        className="card-form"
        onSubmit={(e) => {
          e.preventDefault();
          if (body && approved && confirmed && !submit.isPending) submit.mutate(body);
        }}
      >
        <div className="grid-2">
          <label className="field">
            <span className="label">Trader type</span>
            <select required value={form.traderType} onChange={(e) => set('traderType', e.target.value)}>
              <option value="">Choose</option><option value="business">Business</option><option value="individual">Individual trader</option>
            </select>
          </label>
          {text('tradingName', 'Trading name', 200)}
          <label className="field">
            <span className="label">Registration country</span>
            <select required value={form.registrationCountryId} onChange={(e) => set('registrationCountryId', e.target.value)}>
              <option value="">Choose</option>
              {countries.data.items.map((c) => <option key={c.id} value={c.id}>{c.name}</option>)}
            </select>
          </label>
          {text('registrationNumber', business ? 'Registration number' : 'Registration number (optional)', 100, { required: business })}
          {text('activities', 'Trading activities', 1500)}
          {text('yearsOfExperience', 'Years of experience', 3, number)}
          {text('previousShipmentCount', 'Previous shipments', 6, number)}
        </div>
        <label className="checkbox">
          <input type="checkbox" checked={confirmed} onChange={(e) => setConfirmed(e.target.checked)} />
          This Deal Broker signed the agreement uploaded above, and these details match the documents.
        </label>
        {!approved && <p role="note">You can submit once the identity check is approved.</p>}
        {submit.error && <ErrorNote error={submit.error} />}
        <button type="submit" className="btn btn-primary" disabled={!body || !approved || !confirmed || submit.isPending}>{submit.isPending ? 'Submitting…' : 'Submit for review'}</button>
      </form>
    </Card>
  );
}

export function BrokerRegistrationPage() {
  const { id = '' } = useParams();
  const me = useMe();
  const qc = useQueryClient();
  const allowed = me.permissions.includes('application.review');
  // Each read is audited on the server, so do not repeat it on window focus.
  const q = useQuery({ queryKey: ['broker-registration', me.id, id], queryFn: () => brokerRegistration(id), enabled: allowed, retry: false, refetchOnWindowFocus: false });
  if (!allowed) return <Page title="Deal Broker registration">{denied}</Page>;
  const data = q.data;
  const open = data?.status === 'draft' || data?.status === 'returned';
  return (
    <Page title={data ? `Register Deal Broker: ${data.displayName}` : 'Deal Broker registration'}>
      <p><Link to="/brokers/registrations">Registrations in progress</Link></p>
      {q.isPending ? <Loading /> : q.error ? <ErrorNote error={q.error} /> : !data ? null : !open ? <Empty>{closed[data.status] ?? 'This registration is not open.'}</Empty> : (
        <>
          {data.status === 'returned' && <p role="note">Returned for correction: <bdi>{data.decisionReason}</bdi></p>}
          <Card title="Next steps">
            <ol>
              <li>
                Identity check: <Status value={data.kycStatus} />{' '}
                {data.kycStatus !== 'approved' && <>
                  {!data.signedIn && <>The Deal Broker signs in to the Deal Broker app with <bdi>{data.email}</bdi>. </>}
                  They accept the terms and submit it in the app. <Link to={`/brokers/registrations/${id}/kyc`}>Prepare the details and ID documents</Link>
                </>}
              </li>
              <li>Upload the trading evidence and the agreement the Deal Broker signed. A business also needs its trade licence.</li>
              <li>Fill in the trading details and submit. A different staff member reviews it; you cannot review what you uploaded or submitted.</li>
            </ol>
          </Card>
          <DocumentUpload
            kinds={kinds}
            hint="The newest file of each kind is sent for review."
            send={async (file) => {
              await uploadBrokerDocument(id, file);
              await qc.invalidateQueries({ queryKey: ['broker-registration'] });
            }}
          />
          <Card title="Files to send">
            <dl className="details">
              {(Object.keys(kinds) as Kind[]).map((kind) => {
                const file = newest(data, kind);
                return <div key={kind} className="details-row"><dt>{kinds[kind]}</dt><dd>{file ? <><bdi>{file.filename}</bdi> · {dateTime(file.uploadedAt)}</> : 'Not uploaded'}</dd></div>;
              })}
            </dl>
          </Card>
          <Trading id={id} data={data} />
        </>
      )}
    </Page>
  );
}
