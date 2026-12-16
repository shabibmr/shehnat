StatusChip shows one of the ten brand states with an outline icon, a coloured border and a word, so status never relies on colour alone.

Pass `status` as exactly one of: Draft, Pending, In Review, Approved, Funded, In Transit, Completed, Settled, Failed, Cancelled. Tone mapping: Draft and Cancelled neutral; Pending and In Review attention; Approved, Funded, Completed and Settled positive; In Transit progress; Failed negative. The label stays charcoal because the supplied `warning` colour misses 4.5:1 as text. Do not invent new state names or free-text chips.
