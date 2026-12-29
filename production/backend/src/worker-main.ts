import {workerEntry} from './worker-entry.js';
// Explicit invocation only: node dist/worker-main.js. Entry itself refuses unapproved targets.
workerEntry().catch(()=>{console.error('worker startup or service failed');process.exitCode=1});
