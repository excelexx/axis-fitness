/**
 * Build-time proof that no model key ships in the bundle.
 *
 * `devApiKey()` is gated on `import.meta.env.DEV`, so a production build should
 * eliminate the branch and the value with it. That is easy to break by accident
 * — one stray read of the env var outside the guard puts a live credential in
 * every copy of the app — so this checks the artefact rather than trusting the
 * source.
 *
 * Compares against the developer's own .env.local when present, which is the
 * key most likely to leak, and also looks for the raw env-var name.
 */

import { readFileSync, readdirSync, statSync } from 'node:fs';
import { join } from 'node:path';

const DIST = 'dist';

let devKey = '';
try {
  const line = readFileSync('.env.local', 'utf8')
    .split('\n')
    .find((row) => row.startsWith('VITE_GEMINI_API_KEY='));
  devKey = line ? line.slice('VITE_GEMINI_API_KEY='.length).trim() : '';
} catch {
  // No .env.local is the normal case in CI.
}

const files = [];
(function walk(dir) {
  for (const entry of readdirSync(dir)) {
    const full = join(dir, entry);
    if (statSync(full).isDirectory()) walk(full);
    else files.push(full);
  }
})(DIST);

const problems = [];
for (const file of files) {
  const text = readFileSync(file, 'utf8');
  if (devKey.length >= 12 && text.includes(devKey)) {
    problems.push(`${file}: contains the key from .env.local`);
  }
  if (text.includes('VITE_GEMINI_API_KEY')) {
    problems.push(`${file}: references VITE_GEMINI_API_KEY`);
  }
}

if (problems.length > 0) {
  console.error('Key check failed — a model key would ship to every user:');
  for (const problem of problems) console.error(`  - ${problem}`);
  process.exit(1);
}

console.log(`Key check passed: ${files.length} files, no model key in the bundle.`);
