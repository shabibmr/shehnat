import type { ApprovalRequest } from '../api/endpoints';

export type AssignmentFilter = 'all' | 'mine' | 'unassigned' | 'other';
type Row = Pick<ApprovalRequest, 'subject_type' | 'assigned_to'>;

// Only filter already-authorized rows from the server. Preserve server ordering.
// This is not a replacement for backend pagination and filtering.
export function filterReviewQueue<T extends Row>(rows: readonly T[], actorId: string, type: string, assignment: AssignmentFilter): T[] {
  return rows.filter(row => (!type || row.subject_type === type) &&
    (assignment === 'all' ||
      (assignment === 'mine' && row.assigned_to === actorId) ||
      (assignment === 'unassigned' && row.assigned_to === null) ||
      (assignment === 'other' && row.assigned_to !== null && row.assigned_to !== actorId)));
}
export function reviewQueueTypes(rows: readonly Row[], selected: string): string[] {
  return [...new Set([...rows.map(row => row.subject_type), ...(selected ? [selected] : [])])].sort();
}
