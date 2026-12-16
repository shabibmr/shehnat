MoneyRow is one line of a financial breakdown: label left, amount right, tabular figures.

Stack rows to show gross amount, fees, deductions and net amount: `line` for gross and fee lines, `deduction` for amounts taken off (prefixed with a minus sign, not coloured), `net` for the final total (heavier, with a rule above). Provide `amount` as a formatted string and `currency` on every row. Use `source` to say where a rate or calculation comes from.
