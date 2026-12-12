import {defineConfig} from '@playwright/test';
export default defineConfig({
 testDir:'./e2e',workers:1,retries:0,
 use:{baseURL:'http://127.0.0.1:5173',browserName:'chromium'},
 webServer:{command:'npm run dev -- --host 127.0.0.1 --strictPort',url:'http://127.0.0.1:5173',reuseExistingServer:false,env:{VITE_AUTH_MODE:'dev'}},
});
