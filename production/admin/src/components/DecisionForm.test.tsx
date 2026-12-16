import {describe,expect,it,vi} from 'vitest';
import {renderToStaticMarkup} from 'react-dom/server';
import {ApiError} from '../api/client';
import {DecisionForm,ErrorNote} from './ui';
vi.mock('../lib/draft',()=>({useDraft:()=>['',()=>{},()=>{}]}));
describe('review decision and error components',()=>{
 it('requires an explicit choice before confirmation',()=>{
  const html=renderToStaticMarkup(<DecisionForm draftKey="synthetic" onSubmit={()=>{}} pending={false}/>);
  expect(html).toContain('Return for changes');
  expect(html).toMatch(/<button[^>]*disabled=""[^>]*>Choose a decision/);
 });
 it('disables confirmation while saving',()=>{
  const html=renderToStaticMarkup(<DecisionForm draftKey="synthetic" onSubmit={()=>{}} pending/>);
  expect(html).toMatch(/<button[^>]*disabled=""[^>]*>Saving/);
 });
 it('displays a safe request reference without leaking unknown error details',()=>{
  const html=renderToStaticMarkup(<ErrorNote error={new ApiError(409,'stale_version','req-test')}/>);
  expect(html).toContain('role="alert"');
  expect(html).toContain('Reference: req-test');
  expect(html).toContain('Show support reference');
  expect(renderToStaticMarkup(<ErrorNote error={new Error('private token')}/>)).not.toContain('private token');
 });
});
