import {describe,it,expect} from 'vitest';
import {renderToStaticMarkup} from 'react-dom/server';
import {QueryClient,QueryClientProvider} from '@tanstack/react-query';
import {TermsOfferPanel} from './TermsOfferPanel';

describe('TermsOfferPanel',()=>{
 it('disables financial term inputs while another review command is pending',()=>{
  const client=new QueryClient();
  const html=renderToStaticMarkup(<QueryClientProvider client={client}><TermsOfferPanel id="review" version={2} disabled runCommand={async command=>command()} onOffered={async()=>{}}/></QueryClientProvider>);
  expect(html).toContain('<fieldset disabled=""');
  expect(html).toMatch(/<button[^>]*disabled=""[^>]*>Send revised terms/);
 });
});
