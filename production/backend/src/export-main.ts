import {disposableExportEntry} from './export-entry.js';
disposableExportEntry().catch(()=>{console.error('disposable report processor failed');process.exitCode=1});
