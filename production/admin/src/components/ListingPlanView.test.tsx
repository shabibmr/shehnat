import { renderToStaticMarkup } from 'react-dom/server';
import { expect, test, vi } from 'vitest';
import type { ListingDetail } from '../api/endpoints';
import { ListingPlanView } from './ListingPlanView';

vi.mock('../api/reference', () => ({ useCategoryName: () => () => 'Food', useCountryName: () => () => 'India' }));

test('shows which goods lines come from the product list', () => {
  const detail = {
    listing: { listing_number: 'L-1', status: 'in_review' },
    plan: { revision: 1, name: 'Dates', loading_port_name: 'Mundra (INMUN)', discharge_port_name: null },
    shipments: [{ id: 's', shipment_number: 1, name: 'One', steps: [], items: [
      { id: 'a', description: 'Dates premium', quantity: '2', unit: 'carton', product_id: 'p', product_name: 'Dates · A' },
      { id: 'b', description: 'Typed goods', quantity: '1', unit: 'kg', product_id: null, product_name: null },
    ] }],
  } as unknown as ListingDetail;
  expect(renderToStaticMarkup(<ListingPlanView detail={detail} />)).toContain('Mundra (INMUN) → Not set');
  expect(renderToStaticMarkup(<ListingPlanView detail={detail} />))
    .toContain('Dates premium (2 carton) · product list: Dates · A; Typed goods (1 kg)');
});
