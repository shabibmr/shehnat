# Transaction and worker diagnostics
Rollback failure causes pool-client disposal rather than normal reuse. Added fixed-cardinality counters for BE-23 local worker status strings. Unknown statuses increment one counter without becoming labels. No actual worker wiring, exporter, alerting or runtime modification. Regression tests authored, not executed.
