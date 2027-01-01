import { useQuery } from '@tanstack/react-query';
import { overrun } from '../api/overrun';
import { useMe } from '../auth/auth';
import { OperationsOverview } from '../components/OperationsOverview';
import { TreasuryOverview } from '../components/TreasuryOverview';
import { SectionPage } from './SectionPage';

export function ReportsPage() {
  const treasury = useMe().permissions.includes('treasury.manage');
  const cap = useQuery({ queryKey: ['overrun-capabilities'], queryFn: overrun.capabilities, retry: false });
  const operations = !cap.error && cap.data?.operations === true;
  return (
    <SectionPage to="/reports">
      {operations || treasury ? (
        <>
          {operations && <OperationsOverview />}
          {treasury && <TreasuryOverview />}
        </>
      ) : undefined}
    </SectionPage>
  );
}
