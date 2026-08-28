import { defineConfig, type Plugin } from 'vite';
import react from '@vitejs/plugin-react';
import { cspMetaValue, securityHeaders } from './tools/csp';

/** Applies the real security headers to the dev and preview servers. */
function securityHeadersPlugin(): Plugin {
  return {
    name: 'axis:security-headers',
    configureServer(server) {
      server.middlewares.use((_req, res, next) => {
        for (const [key, value] of Object.entries(securityHeaders({ dev: true }))) {
          res.setHeader(key, value);
        }
        next();
      });
    },
    configurePreviewServer(server) {
      server.middlewares.use((_req, res, next) => {
        for (const [key, value] of Object.entries(securityHeaders({ dev: false }))) {
          res.setHeader(key, value);
        }
        next();
      });
    },
    transformIndexHtml(html, ctx) {
      const csp = cspMetaValue({ dev: ctx.server !== undefined });
      return html.replace('%CSP%', csp);
    },
  };
}

/** Emits host configuration so the deployed app carries the same headers. */
function deployConfigPlugin(): Plugin {
  return {
    name: 'axis:deploy-config',
    apply: 'build',
    generateBundle() {
      const headers = securityHeaders({ dev: false });
      const netlify = ['/*', ...Object.entries(headers).map(([k, v]) => `  ${k}: ${v}`)].join('\n');
      this.emitFile({ type: 'asset', fileName: '_headers', source: `${netlify}\n` });
      this.emitFile({
        type: 'asset',
        fileName: 'vercel.json',
        source: `${JSON.stringify(
          {
            headers: [
              {
                source: '/(.*)',
                headers: Object.entries(headers).map(([key, value]) => ({ key, value })),
              },
            ],
          },
          null,
          2,
        )}\n`,
      });
    },
  };
}

export default defineConfig({
  plugins: [react(), securityHeadersPlugin(), deployConfigPlugin()],
  build: {
    target: 'es2022',
    sourcemap: false,
    cssCodeSplit: false,
    modulePreload: { polyfill: false },
    rollupOptions: {
      output: {
        // Deterministic, content-addressed names keep the SW cache honest.
        entryFileNames: 'assets/[name].[hash].js',
        chunkFileNames: 'assets/[name].[hash].js',
        assetFileNames: 'assets/[name].[hash][extname]',
      },
    },
  },
  server: { port: 5173, strictPort: false, host: '127.0.0.1' },
  preview: { port: 4173, host: '127.0.0.1' },
});
