import { describe, expect, it, vi } from 'vitest';
import { renderToStaticMarkup } from 'react-dom/server';
import { EvidencePreview } from './EvidencePreview';
import { ApprovalHistory } from './ApprovalHistory';
import { ReviewLoading } from './ReviewLoading';

describe('shared private review presentation',()=>{
  it('starts with a named disclosure control, no evidence fetch and no URL',()=>{
    const load=vi.fn(async()=>new Blob());
    const html=renderToStaticMarkup(<EvidencePreview load={load} mime="image/png" label="Passport"/>);
    expect(html).toContain('aria-label="Preview Passport"');
    expect(html).toContain('aria-expanded="false"');
    expect(html).toContain('aria-controls=');
    expect(html).toContain('review-preview-panel" hidden=""');
    expect(html).not.toContain('blob:');
    expect(html).not.toContain('<img');
    expect(html).not.toContain('<iframe');
    expect(html).not.toContain('style=');
    expect(load).not.toHaveBeenCalled();
  });
  it('does not mount a history query while closed',()=>{
    // No QueryClient is provided: mounting a query here would throw.
    const html=renderToStaticMarkup(<ApprovalHistory requestId="synthetic" version={1}/>);
    expect(html).toContain('Show history');
    expect(html).toContain('aria-expanded="false"');
    expect(html).toContain('review-history-panel" hidden=""');
    expect(html).not.toContain('Actor');
    expect(html).not.toContain('style=');
  });
  it('provides a readable loading status and decorative still skeleton',()=>{
    const html=renderToStaticMarkup(<ReviewLoading label="Loading private evidence"/>);
    expect(html).toContain('role="status"');
    expect(html).toContain('Loading private evidence');
    expect(html).toContain('review-skeleton" aria-hidden="true"');
  });
});
