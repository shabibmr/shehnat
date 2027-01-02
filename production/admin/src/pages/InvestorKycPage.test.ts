import { expect, it } from 'vitest';
import { detailsBody } from './InvestorKycPage';

const empty = { firstName: ' Amina ', lastName: '', dateOfBirth: '', nationalityId: '', residenceId: '', occupation: '', sourceOfFunds: '', mobile: '', line1: '', line2: '', city: '', region: '', postalCode: '' };

it('leaves blank answers out so the investor fills them in', () => {
  expect(JSON.parse(JSON.stringify(detailsBody(empty, 3)))).toEqual({ version: 3, firstName: 'Amina' });
});
it('groups address answers', () => {
  expect(JSON.parse(JSON.stringify(detailsBody({ ...empty, line1: '1 Road', city: 'Dubai' }, 1)))).toEqual({ version: 1, firstName: 'Amina', address: { line1: '1 Road', city: 'Dubai' } });
});
