import { useRef, useState } from 'react';
import { useMutation } from '@tanstack/react-query';
import { captureApiSession } from '../api/client';
import { base64, isProofType, validProof, type ProofType } from '../lib/proofFile';
import { Card, ErrorNote } from './ui';

/** Uploads one document at a time for someone else's account. */
export function DocumentUpload<K extends string>({ kinds, hint, send }: {
  kinds: Record<K, string>;
  hint: string;
  send: (file: { documentType: K; mimeType: ProofType; filename: string; base64: string }) => Promise<unknown>;
}) {
  const input = useRef<HTMLInputElement>(null);
  const [kind, setKind] = useState(Object.keys(kinds)[0] as K);
  const [file, setFile] = useState<File | null>(null);
  const [done, setDone] = useState<string[]>([]);
  const upload = useMutation({
    mutationFn: async (chosen: File) => {
      const ensure = captureApiSession();
      const data = await base64(chosen);
      ensure();
      if (!isProofType(chosen.type)) throw new Error('file type');
      await send({ documentType: kind, mimeType: chosen.type, filename: chosen.name.slice(-200), base64: data });
      return `${kinds[kind]}: ${chosen.name}`;
    },
    onSuccess: (label) => {
      setDone((all) => [...all, label]);
      setFile(null);
      if (input.current) input.current.value = '';
    },
  });
  return (
    <Card title="Documents">
      <p className="muted">
        {hint} PDF, JPEG or PNG, up to 5 MB. Each file is scanned for viruses, and your name is recorded as the uploader.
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
            <select value={kind} disabled={upload.isPending} onChange={(e) => setKind(e.target.value as K)}>
              {Object.entries<string>(kinds).map(([value, label]) => <option key={value} value={value}>{label}</option>)}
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
