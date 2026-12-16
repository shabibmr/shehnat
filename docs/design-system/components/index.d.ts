import type { ReactNode } from 'react';

export type Status = 'Draft' | 'Pending' | 'In Review' | 'Approved' | 'Funded' | 'In Transit' | 'Completed' | 'Settled' | 'Failed' | 'Cancelled';

export interface ButtonProps { variant?: 'primary' | 'secondary' | 'ghost' | 'danger'; type?: 'button' | 'submit'; disabled?: boolean; onClick?: () => void; children: ReactNode; className?: string }
export interface StatusChipProps { status: Status; className?: string }
export interface KpiCardProps { label: string; value: string; currency?: string; asOf?: string; source?: string; className?: string }
export interface MoneyRowProps { label: string; amount: string; currency?: string; kind?: 'line' | 'deduction' | 'net'; source?: string; className?: string }
export interface ShipmentCardProps { commodity: string; origin: string; destination: string; targetAmount: string; currency?: string; status: Status; participation?: string; terms?: { label: string; value: string }[]; reference?: string; className?: string }
export interface TimelineProps { steps: { title: string; date?: string; detail?: string; state?: 'done' | 'current' | 'upcoming' }[]; className?: string }
export interface EmptyStateProps { title: string; body?: string; action?: ReactNode; className?: string }
