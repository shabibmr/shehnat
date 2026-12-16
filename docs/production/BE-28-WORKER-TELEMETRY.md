# BE-28 checkpoint
- [x] Bounded worker telemetry adapter using BE-23 actual batch and registration report contracts; counts published, failed, lost leases, idle, errors and duration without event identifiers or payloads.
- [ ] Wire into BE-23 worker runtime after integration, queue backlog/age/dead-letter monitoring, secure export and alert policy.
- [ ] Verify actual worker behavior and metrics in combined acceptance. No tests run, no worker started or grants changed.
