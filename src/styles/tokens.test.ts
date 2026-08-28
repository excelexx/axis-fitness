import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { describe, expect, it } from 'vitest';
import { color, cssVarName } from './tokens';

// Read the stylesheet as a file rather than importing it: the point of this test
// is to compare the literal text of tokens.css with the constants in tokens.ts.
const css = readFileSync(resolve(process.cwd(), 'src/styles/tokens.css'), 'utf8');

function readCssVar(name: string): string | undefined {
  const match = new RegExp(`${name}:\\s*([^;]+);`).exec(css);
  return match?.[1]?.trim();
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
