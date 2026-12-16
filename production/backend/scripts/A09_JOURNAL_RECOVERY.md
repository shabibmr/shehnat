# A09 offline journal lock recovery

Never remove an admission lock based on age, PID absence or a timeout. This procedure is for the dedicated local journal only.

1. Obtain recorded independent operator approval and a maintenance window. Stop all journal writers and prevent new writers, including restart supervisors and alternate hosts sharing storage. Verify this externally; a boolean passed to the helper is not proof of quiescence.
2. Preserve a read-only snapshot of the entire journal and identify all ambiguous deliveries. Do not dispatch or delete claims, receipts, completion markers or temporary files.
3. Use an owner-private evidence directory on the same filesystem, outside the journal directory. Record the lock identity with inspectAbandonedAdmissionLock. Retain approval, identity, snapshot digest and maintenance evidence in the operator record.
4. While exclusive maintenance remains in force, invoke recoverAbandonedAdmissionLock with the exact inspected identity, unique approval ID and explicit writer-stopped confirmation. The helper retains the lock inode in the evidence directory before unlinking and synchronizing the journal directory.
5. If any check or fsync fails, stop and reconcile the retained evidence manually. Never retry blindly or remove a replacement lock.
6. Review the preserved journal and reverify signed receipts before restarting writers. Ambiguous claims remain blocked; this procedure never authorizes redispatch or production activation.

The helper assumes exclusive offline access, trusted filesystem paths and externally authorized maintenance. It is not a distributed lock fencing protocol or an independent operator authorization system.
