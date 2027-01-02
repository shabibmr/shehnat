import { useState, type FormEvent } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { api, type Product } from '../api/endpoints';
import { useMe } from '../auth/auth';
import { Card, Empty, ErrorNote, Loading, Page } from '../components/ui';
import { emptyProduct, productFields, productProblem, validReason, type ProductDraft } from '../lib/masterPolicy';
import { ExportButtons } from '../components/ExportButtons';
import { productsReport } from '../lib/reports';

const draftOf = (p: Product): ProductDraft => ({
  code: p.code,
  name: p.name,
  categoryId: p.category_id,
  unit: p.unit,
  description: p.description ?? '',
  hsCode: p.hs_code ?? '',
  grade: p.grade ?? '',
  packaging: p.packaging ?? '',
  netWeightKg: p.net_weight_kg ?? '',
  originCountryId: p.origin_country_id ?? '',
  shelfLifeDays: p.shelf_life_days === null ? '' : String(p.shelf_life_days),
  storageConditions: p.storage_conditions ?? '',
  certificates: p.certificates.join('\n'),
  active: p.is_active,
});

function Products() {
  const client = useQueryClient();
  const [search, setSearch] = useState('');
  const [filter, setFilter] = useState({ q: '', categoryId: '' });
  const [offset, setOffset] = useState(0);
  const [editing, setEditing] = useState<Product | null>(null);
  const [draft, setDraft] = useState(emptyProduct);
  const [reason, setReason] = useState('');

  const list = useQuery({
    queryKey: ['products', filter, offset],
    queryFn: () => api.products(filter.q, filter.categoryId, offset),
    retry: false,
  });
  const categories = useQuery({
    queryKey: ['master-data', 'product-categories', 0],
    queryFn: () => api.masterData('product-categories', 0),
  });
  const units = useQuery({ queryKey: ['units'], queryFn: api.units, retry: false });
  const countries = useQuery({ queryKey: ['meta', 'countries'], queryFn: api.countries });

  const reset = (row: Product | null = null) => {
    setEditing(row);
    setDraft(row ? draftOf(row) : emptyProduct);
    setReason('');
    save.reset();
  };
  const current = editing ? list.data?.items.find((p) => p.id === editing.id) : undefined;
  const stale = !!current && current.version !== editing?.version;
  const problem = productProblem(draft);
  const ready = !problem && validReason(reason) && !stale;
  const save = useMutation({
    mutationFn: () =>
      api.saveProduct({
        ...productFields(draft),
        ...(editing ? { id: editing.id, version: editing.version } : {}),
        reason: reason.trim(),
      }),
    onSuccess: () => {
      setEditing(null);
      setDraft(emptyProduct);
      setReason('');
    },
    onSettled: () => client.invalidateQueries({ queryKey: ['products'] }),
  });

  const categoryName = (id: string) => categories.data?.items.find((c) => c.id === id)?.name ?? id;
  const page = (next: number) => {
    reset();
    setOffset(next);
  };
  const apply = (next: { q: string; categoryId: string }) => {
    reset();
    setOffset(0);
    setFilter(next);
  };
  const submitSearch = (e: FormEvent) => {
    e.preventDefault();
    apply({ ...filter, q: search.trim() });
  };
  const input = (key: Exclude<keyof ProductDraft, 'active'>, label: string, max: number) => (
    <label className="field">
      <span className="label">{label}</span>
      <input value={draft[key]} maxLength={max} onChange={(e) => setDraft({ ...draft, [key]: e.target.value })} />
    </label>
  );

  return (
    <>
      <Card title="Products">
        <form onSubmit={submitSearch}>
          <label className="field">
            <span className="label">Search by name, code or HS code</span>
            <input type="search" value={search} maxLength={200} onChange={(e) => setSearch(e.target.value)} />
          </label>
          <label className="field">
            <span className="label">Category</span>
            <select value={filter.categoryId} onChange={(e) => apply({ q: search.trim(), categoryId: e.target.value })}>
              <option value="">All categories</option>
              {categories.data?.items.map((c) => (
                <option key={c.id} value={c.id}>{c.name}</option>
              ))}
            </select>
          </label>
          <button type="submit" className="btn btn-secondary btn-sm">Search</button>
        </form>
        <ExportButtons report="products" name="Products" build={() => productsReport(filter.q, filter.categoryId)} />
        {categories.error && <ErrorNote error={categories.error} />}
        {list.isPending ? (
          <Loading />
        ) : list.error ? (
          <ErrorNote error={list.error} />
        ) : (
          <>
            {list.data.items.length ? (
              <div className="table-wrap">
                <table className="table">
                  <thead>
                    <tr>
                      <th scope="col">Product</th>
                      <th scope="col">Category</th>
                      <th scope="col">Unit</th>
                      <th scope="col">HS code</th>
                      <th scope="col">Status</th>
                      <th scope="col">Action</th>
                    </tr>
                  </thead>
                  <tbody>
                    {list.data.items.map((p) => (
                      <tr key={p.id}>
                        <td>
                          {p.name}
                          {p.grade && ` · ${p.grade}`}
                          <div className="muted">{p.code}</div>
                        </td>
                        <td>{categoryName(p.category_id)}</td>
                        <td>{p.unit}</td>
                        <td>{p.hs_code}</td>
                        <td>{p.is_active ? 'Active' : 'Inactive'}</td>
                        <td>
                          <button type="button" className="btn btn-secondary btn-sm" disabled={save.isPending} onClick={() => reset(p)}>
                            Edit
                          </button>
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            ) : (
              <Empty>No products found.</Empty>
            )}
            <button type="button" className="btn btn-secondary btn-sm" disabled={offset === 0} onClick={() => page(Math.max(0, offset - 100))}>
              Previous
            </button>{' '}
            <button type="button" className="btn btn-secondary btn-sm" disabled={!list.data.hasMore} onClick={() => page(offset + 100)}>
              Next
            </button>
          </>
        )}
      </Card>
      <Card title={editing ? `Edit ${editing.name}` : 'Add product'}>
        <form
          onSubmit={(e) => {
            e.preventDefault();
            if (ready && !save.isPending) save.mutate();
          }}
        >
          {stale && <p role="alert">This product changed. Cancel and select it again before saving.</p>}
          <fieldset disabled={save.isPending}>
            <label className="field">
              <span className="label">Code (cannot change after creation)</span>
              <input value={draft.code} maxLength={30} disabled={!!editing} onChange={(e) => setDraft({ ...draft, code: e.target.value })} />
            </label>
            {input('name', 'Name', 200)}
            <label className="field">
              <span className="label">Product category</span>
              <select value={draft.categoryId} onChange={(e) => setDraft({ ...draft, categoryId: e.target.value })}>
                <option value="">Select category</option>
                {categories.data?.items
                  .filter((c) => c.is_active || c.id === draft.categoryId)
                  .map((c) => (
                    <option key={c.id} value={c.id}>{c.name}</option>
                  ))}
              </select>
            </label>
            <label className="field">
              <span className="label">Unit (managed under Masters, Units)</span>
              <select value={draft.unit} onChange={(e) => setDraft({ ...draft, unit: e.target.value })}>
                <option value="">Select unit</option>
                {/* A product keeps a unit that was later renamed or deactivated. */}
                {editing && !units.data?.items.some((u) => u.is_active && u.name === editing.unit) && (
                  <option value={editing.unit}>{editing.unit}</option>
                )}
                {units.data?.items
                  .filter((u) => u.is_active)
                  .map((u) => (
                    <option key={u.id} value={u.name}>{u.name}</option>
                  ))}
              </select>
            </label>
            {units.error && <ErrorNote error={units.error} />}
            {input('grade', 'Grade or specification (optional)', 200)}
            {input('hsCode', 'HS code (optional)', 12)}
            {input('packaging', 'Packaging (optional)', 200)}
            {input('netWeightKg', 'Net weight of one unit in kg (optional)', 13)}
            <label className="field">
              <span className="label">Country of origin (optional)</span>
              <select value={draft.originCountryId} onChange={(e) => setDraft({ ...draft, originCountryId: e.target.value })}>
                <option value="">Not set</option>
                {countries.data?.items.map((c) => (
                  <option key={c.id} value={c.id}>{c.name}</option>
                ))}
              </select>
            </label>
            {countries.error && <ErrorNote error={countries.error} />}
            {input('shelfLifeDays', 'Shelf life in days (optional)', 4)}
            {input('storageConditions', 'Storage conditions (optional)', 500)}
            <label className="field">
              <span className="label">Required certificates, one per line (optional)</span>
              <textarea value={draft.certificates} onChange={(e) => setDraft({ ...draft, certificates: e.target.value })} />
            </label>
            <label className="field">
              <span className="label">Description (optional)</span>
              <textarea value={draft.description} maxLength={2000} onChange={(e) => setDraft({ ...draft, description: e.target.value })} />
            </label>
            <label className="checkbox">
              <input type="checkbox" checked={draft.active} onChange={(e) => setDraft({ ...draft, active: e.target.checked })} />
              Active
            </label>
            <label className="field">
              <span className="label">Audit reason (required)</span>
              <textarea value={reason} maxLength={1000} onChange={(e) => setReason(e.target.value)} />
            </label>
            {problem && (draft.code || draft.name) && <p className="muted">{problem}</p>}
            <button type="submit" className="btn btn-primary" disabled={!ready || save.isPending}>Save product</button>{' '}
            <button type="button" className="btn btn-secondary" onClick={() => reset()}>Clear / cancel</button>
          </fieldset>
        </form>
        {save.error && <ErrorNote error={save.error} />}
      </Card>
    </>
  );
}

// The server also requires the owner for every product read and save.
export function ProductsPage() {
  const me = useMe();
  const owner = me.canReopenRegistrations === true && me.permissions.includes('settings.manage');
  return <Page title="Products">{owner ? <Products /> : <Empty>Owner access required.</Empty>}</Page>;
}
