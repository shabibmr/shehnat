---
name: deploy-investor
description: Build the Shehnat Investor web app with the staging config and deploy it to Firebase preview and live. Use when the owner says "deploy", "update preview", "update live", "update preview and live" or types /deploy-investor. Web only, not the Android APK.
---

# Deploy the Investor web app

"Update preview and live" means both sites below. If the owner asks only for preview, stop after step 3.

| | |
|---|---|
| Firebase project | `shehnat-staging` |
| Preview channel | `ui-pr229` (for `ui-by-claude`; for any other branch, ask) |
| Preview | https://shehnat-staging--ui-pr229-c5409rzl.web.app/investor/ |
| Live | https://shehnat-staging.web.app/investor/ |

## 1. Check the checkout

The build needs a clean checkout. If there are uncommitted changes, say so and ask whether to commit them first. Commit subjects end with `[skip ci]`.

## 2. Build

In `production/investor`. `<main>` is the first entry of `git worktree list`; the config files exist only there.

```bash
python3 scripts/build_investor.py staging web \
  --options <main>/production/investor/config/web.local.json \
  --targets <main>/production/investor/config/targets.local.json
```

## 3. Deploy preview

Copy into a new, empty scratch folder: `build/web` as `public/investor`, and `.claude/skills/declutter-page/assets/firebase.json` as `firebase.json`. From that folder:

```bash
firebase hosting:channel:deploy ui-pr229 --project shehnat-staging --config firebase.json --expires 14d
```

## 4. Update live

```bash
firebase hosting:clone shehnat-staging:ui-pr229 shehnat-staging:live
```

## 5. Check

For each site updated, the page answers 200 and its `main.dart.js` has the same SHA-256 as the one built. Live can serve the old file for a short while; wait and check again before calling it failed.

```bash
shasum -a 256 public/investor/main.dart.js
curl -s -o /dev/null -w '%{http_code}\n' <site>
curl -s -H 'Cache-Control: no-cache' <site>main.dart.js | shasum -a 256
```

Report the commit deployed, the links, the preview expiry date, and what was not checked (you do not sign in; the staging server may be older than the app). If the Firebase login has expired, ask the owner to type `! firebase login --reauth`.
