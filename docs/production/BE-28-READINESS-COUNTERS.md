# Readiness counters
Bounded in-memory operational counts distinguish caller deadlines from database query failures, cache hits and coalesced probes. Counters are exposed only to the internal caller, not a public endpoint. No error contents or identifiers. Counters are process-local and reset at restart. Tests authored, not executed.
