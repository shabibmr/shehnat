# BE-27 checkpoint
- [x] Optional `--cyclonedx` projection with CycloneDX 1.5 component and dependency graph, installed-path refs, nested dependency resolution and explicit unresolved optional/peer evidence. Required missing references fail closed. Tarball hashes identified as lockfile metadata rather than installed binary hashes.
- [ ] Validate exact output against schema and actual npm resolution; verify installed artifacts/OS SBOM and provenance, upstream image/action pins and advisory audit.
- [ ] No script, schema validator, install, audit, tests or CI executed. Not a signed or certified SBOM.
