/// <reference types="vitest/config" />
import { defineConfig, loadEnv } from 'vite';
import react from '@vitejs/plugin-react';
import { configDefaults } from 'vitest/config';

// In development the admin talks to the backend through this proxy, so the
// browser sees one origin and no CORS setup is needed. In production, serve
// the built files and the API from the same origin (see README).
export default defineConfig(({ mode }) => {
  const env = loadEnv(mode, '.', '');
  const target = env.VITE_API_TARGET || 'http://localhost:8080';
  return {
    plugins: [react()],
    server: {
      port: 5173,
      proxy: {
        '/api': { target, changeOrigin: true },
        '/health': { target, changeOrigin: true },
      },
    },
    test: { environment: 'node', exclude: [...configDefaults.exclude, 'e2e/**'] },
  };
});
