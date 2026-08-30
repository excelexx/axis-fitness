import { defineConfig, loadEnv, type Plugin } from 'vite';
import react from '@vitejs/plugin-react';
import { readFileSync, readdirSync, writeFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { cspMetaValue, securityHeaders } from './tools/csp';

/** Applies the real security headers to the dev and preview servers. */
function securityHeadersPlugin(firebaseAuthOrigin: string | undefined): Plugin {
  return {
    name: 'axis:security-headers',
    configureServer(server) {
      server.middlewares.use((_req, res, next) => {
        for (const [key, value] of Object.entries(
          securityHeaders({ dev: true, ...(firebaseAuthOrigin ? { firebaseAuthOrigin } : {}) }),
        )) {
          res.setHeader(key, value);
        }
        next();
      });
    },
    configurePreviewServer(server) {
      server.middlewares.use((_req, res, next) => {
        for (const [key, value] of Object.entries(
          securityHeaders({ dev: false, ...(firebaseAuthOrigin ? { firebaseAuthOrigin } : {}) }),
        )) {
          res.setHeader(key, value);
        }
        next();
      });
    },
    transformIndexHtml(html, ctx) {
      const csp = cspMetaValue({
        dev: ctx.server !== undefined,
        ...(firebaseAuthOrigin ? { firebaseAuthOrigin } : {}),
      });
      return html.replace('%CSP%', csp);
    },
  };
}

/** Emits host configuration so the deployed app carries the same headers. */
function deployConfigPlugin(firebaseAuthOrigin: string | undefined): Plugin {
  let outputDirectory = 'dist';

  return {
    name: 'axis:deploy-config',
    apply: 'build',
    configResolved(config) {
      outputDirectory = config.build.outDir;
    },
    generateBundle() {
      const headers = securityHeaders({
        dev: false,
        ...(firebaseAuthOrigin ? { firebaseAuthOrigin } : {}),
      });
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
    closeBundle() {
      // `public/sw.js` is copied after Rollup's generateBundle hook, so it is
      // not present in that hook's bundle object. Rewrite the copied worker at
      // the end of the Vite build and fail loudly if its marker ever changes.
      const outputPath = resolve(process.cwd(), outputDirectory);
      const workerPath = resolve(outputPath, 'sw.js');
      const source = readFileSync(workerPath, 'utf8');
      const firebaseOrigins = firebaseAuthOrigin
        ? [
            'https://identitytoolkit.googleapis.com',
            'https://securetoken.googleapis.com',
            'https://apis.google.com',
            firebaseAuthOrigin,
          ]
        : [];
      const firebaseMarker = '__AXIS_FIREBASE_AUTH_ORIGINS__';
      const shellMarker = '/* __AXIS_SHELL_ASSETS__ */ []';
      if (!source.includes(firebaseMarker)) {
        throw new Error('Axis service-worker Firebase allowlist marker is missing.');
      }
      if (!source.includes(shellMarker)) {
        throw new Error('Axis service-worker shell-assets marker is missing.');
      }

      const shellAssets = listDeploymentFiles(outputPath)
        .filter((file) => !['_headers', 'sw.js', 'vercel.json'].includes(file))
        .map((file) => `/${file}`)
        .sort();
      if (
        !shellAssets.some((file) => file.endsWith('.js')) ||
        !shellAssets.some((file) => file.endsWith('.css'))
      ) {
        throw new Error('Axis service-worker shell list is missing the built JavaScript or CSS.');
      }

      const rewritten = source
        .replace(firebaseMarker, firebaseOrigins.join(','))
        .replace(shellMarker, JSON.stringify(shellAssets));
      writeFileSync(workerPath, rewritten);
    },
  };
}

export default defineConfig(({ mode }) => {
  const environment = loadEnv(mode, process.cwd(), 'VITE_');
  const firebaseAuthOrigin = configuredFirebaseAuthOrigin(environment);

  return {
    plugins: [
      react(),
      securityHeadersPlugin(firebaseAuthOrigin),
      deployConfigPlugin(firebaseAuthOrigin),
    ],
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
  };
});

function listDeploymentFiles(directory: string, prefix = ''): string[] {
  return readdirSync(directory, { withFileTypes: true }).flatMap((entry) => {
    const relativePath = prefix.length > 0 ? `${prefix}/${entry.name}` : entry.name;
    return entry.isDirectory()
      ? listDeploymentFiles(resolve(directory, entry.name), relativePath)
      : [relativePath];
  });
}

function configuredFirebaseAuthOrigin(
  environment: Record<string, string | undefined>,
): string | undefined {
  const required = [
    'VITE_FIREBASE_API_KEY',
    'VITE_FIREBASE_AUTH_DOMAIN',
    'VITE_FIREBASE_PROJECT_ID',
    'VITE_FIREBASE_APP_ID',
  ] as const;
  if (required.some((key) => (environment[key] ?? '').trim().length === 0)) return undefined;
  const domain = environment.VITE_FIREBASE_AUTH_DOMAIN?.trim() ?? '';
  if (domain.includes('/') || domain.includes(':')) return undefined;
  try {
    const url = new URL(`https://${domain}`);
    return url.hostname === domain ? url.origin : undefined;
  } catch {
    return undefined;
  }
}
