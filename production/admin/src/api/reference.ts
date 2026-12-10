// Reference data (countries, product categories) is public and changes rarely:
// load it once per session and look names up by ID.
import { useQuery } from '@tanstack/react-query';
import { api } from './endpoints';

const hour = 60 * 60 * 1000;

export function useCountryName(): (id: string | null | undefined) => string {
  const q = useQuery({ queryKey: ['meta', 'countries'], queryFn: api.countries, staleTime: hour });
  return (id) => {
    if (!id) return '—';
    const c = q.data?.items.find((x) => x.id === id);
    return c ? c.name : q.isPending ? '…' : 'Unknown country';
  };
}

export function useCategoryName(): (id: string | null | undefined) => string {
  const q = useQuery({ queryKey: ['meta', 'categories'], queryFn: api.categories, staleTime: hour });
  return (id) => {
    if (!id) return '—';
    const c = q.data?.items.find((x) => x.id === id);
    return c ? c.name : q.isPending ? '…' : 'Unknown category';
  };
}
