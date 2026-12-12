import { describe, expect, it } from 'vitest';
import { filterReviewQueue, reviewQueueTypes } from './reviewQueueFilter';

const rows = [
  {id:'1',subject_type:'identity_kyc',assigned_to:null},
  {id:'2',subject_type:'manager_registration',assigned_to:'me'},
  {id:'3',subject_type:'identity_kyc',assigned_to:'other'},
  {id:'4',subject_type:'identity_kyc',assigned_to:'me'},
];
describe('bounded review queue filters', () => {
  it('keeps server order and does not mutate the source', () => {
    expect(filterReviewQueue(rows,'me','','all').map(r=>r.id)).toEqual(['1','2','3','4']);
    expect(filterReviewQueue(rows,'me','identity_kyc','all').map(r=>r.id)).toEqual(['1','3','4']);
    expect(rows.map(r=>r.id)).toEqual(['1','2','3','4']);
  });
  it('combines assignment and subject filters without adding rows', () => {
    expect(filterReviewQueue(rows,'me','identity_kyc','mine').map(r=>r.id)).toEqual(['4']);
    expect(filterReviewQueue(rows,'me','','unassigned').map(r=>r.id)).toEqual(['1']);
    expect(filterReviewQueue(rows,'me','','other').map(r=>r.id)).toEqual(['3']);
    expect(filterReviewQueue(rows,'me','missing','all')).toEqual([]);
  });
  it('preserves the selected type when a refresh removes its last row', () => {
    expect(reviewQueueTypes(rows,'')).toEqual(['identity_kyc','manager_registration']);
    expect(reviewQueueTypes([], 'identity_kyc')).toEqual(['identity_kyc']);
  });
});
