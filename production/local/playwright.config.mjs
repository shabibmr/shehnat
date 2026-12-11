import {defineConfig} from '@playwright/test';
export default defineConfig({testDir:'./tests',workers:1,fullyParallel:false,forbidOnly:true,retries:0,timeout:45000,reporter:[['list'],['json',{outputFile:'test-results/results.json'}],['html',{open:'never'}]],use:{baseURL:'http://127.0.0.1:55173',browserName:'chromium',trace:'off',screenshot:'off',video:'off'}});
