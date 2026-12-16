#!/usr/bin/env bash
# Real nginx container with synthetic static assets and backend. No credentials.
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
network="shehnat-routing-$$"
backend="shehnat-backend-$$"
web="shehnat-web-$$"
cleanup() {
  docker rm -f "$web" "$backend" >/dev/null 2>&1 || true
  docker network rm "$network" >/dev/null 2>&1 || true
  rm -rf "$tmp"
}
trap cleanup EXIT
mkdir -p "$tmp/html/investor/assets"
printf '<html>Admin fixture</html>' > "$tmp/html/index.html"
printf '<html><base href="/investor/">Investor fixture</html>' > "$tmp/html/investor/index.html"
printf '/* test JS */' > "$tmp/html/investor/flutter_bootstrap.js"
chmod -R a+rX "$tmp"
cat > "$tmp/backend.conf" <<'NGINX'
server {
  listen 8080;
  location /api/ { default_type application/json; return 401 '{"code":"authentication_required"}'; }
  location /health/ { default_type application/json; return 200 '{"status":"ok"}'; }
  location / { return 404; }
}
NGINX
docker network create "$network" >/dev/null
docker run -d --name "$backend" --network "$network" --network-alias backend \
  -v "$tmp/backend.conf:/etc/nginx/conf.d/default.conf:ro" nginx:stable-alpine >/dev/null
docker run -d --name "$web" --network "$network" -p 127.0.0.1::8080 \
  -v "$PWD/../admin/staging-nginx.conf:/etc/nginx/conf.d/default.conf:ro" \
  -v "$tmp/html:/usr/share/nginx/html:ro" nginx:stable-alpine >/dev/null
port="$(docker port "$web" 8080/tcp | head -1 | cut -d: -f2)"
origin="http://127.0.0.1:$port"
for i in $(seq 1 30); do
  if curl --fail --silent "$origin/health/ready" >/dev/null; then break; fi
  sleep 1
done
docker exec "$web" nginx -t
node --input-type=module - "$origin" <<'JS'
import assert from 'node:assert/strict';
import {verifyInvestorHosting} from './investor-acceptance.mjs';
const origin=process.argv[2];
await verifyInvestorHosting(fetch,origin);
const admin=await fetch(origin+'/');
assert.equal(admin.status,200);
assert.match(await admin.text(),/Admin fixture/);
for(const path of ['/investor/assets/missing','/investor/canvaskit/missing','/investor/missing.js']){
 const r=await fetch(origin+path);
 assert.equal(r.status,404);
 assert.equal(r.headers.get('x-content-type-options'),'nosniff');
 await r.body?.cancel();
}
const health=await fetch(origin+'/health/ready');
assert.deepEqual(await health.json(),{status:'ok'});
const html=await fetch(origin+'/investor/wallet');
assert.match(html.headers.get('cache-control')??'',/no-cache/);
console.log('Actual Nginx routing and security integration passed');
JS
