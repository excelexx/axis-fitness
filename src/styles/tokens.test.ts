import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { describe, expect, it } from 'vitest';
import { color, cssVarName } from './tokens';

// Read the stylesheet as a file rather than importing it: the point of this test
// is to compare the literal text of tokens.css with the constants in tokens.ts.
const css = readFileSync(resolve(process.cwd(), 'src/styles/tokens.css'), 'utf8');

function readCssVar(name: string): string | undefined {
  // Plain string scanning rather than a built regex: no dynamic RegExp, and the
  // declaration form in tokens.css is fixed.
  const start = css.indexOf(`${name}:`);
  if (start === -1) return undefined;
  const end = css.indexOf(';', start);
  if (end === -1) return undefined;
  return css.slice(start + name.length + 1, end).trim();
}

describe('design tokens', () => {
  it('keeps tokens.ts in step with tokens.css', () => {
    for (const [key, value] of Object.entries(color)) {
      const varName = cssVarName[key as keyof typeof color];
      expect(readCssVar(varName), `${varName} missing from tokens.css`).toBe(value);
    }
  });

  it('defines both module themes', () => {
    expect(css).toContain('.moduleBody');
    expect(css).toContain('.moduleFace');
  });
});
