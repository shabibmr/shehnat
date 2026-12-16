# Deal Broker self-hosted Mac mini CI

This workflow is manual only. No push or pull request trigger.

Run from any authenticated GitHub CLI installation:

```bash
gh workflow run deal-broker-mac-mini.yml --repo shabibmr/shehnat --ref main -f source_branch=feat/dbr-13-testing -f targets=all -f backend=disposable-db
```

After Group 13 is integrated, select source_branch=feat/deal-broker-app.
For a lighter run select targets=web and backend=unit (DB tests may skip),
or backend=none for Flutter only.

Runner requirements: a trusted dedicated macOS self-hosted runner carrying
the labels self-hosted, macOS, and shehnat-mac-mini; Flutter 3.50.2 stable,
Python 3, Node 24+ and npm for backend, Docker and psql for disposable
database tests, Android SDK/JDK 17 and Xcode for native builds. Configure
the runner service PATH for the installed tools. A runner name alone is
not a label; add the custom label in repository runner settings if absent.
Keep secrets and production credentials off this verification runner.
Only trusted maintainers should dispatch trusted, reviewed branches.
No deployment, signing, production database or financial activation.
Private runner logs are not uploaded automatically.
