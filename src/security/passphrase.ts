/**
 * Passphrase strength, judged locally. No API, no wordlist download — a small
 * embedded blocklist plus a structural entropy estimate, which is enough to
 * stop the failure mode that actually matters here: a four-character passphrase
 * guarding a lifetime of body photographs.
 */

export interface PassphraseAssessment {
  /** 0 (unusable) to 4 (strong). Below 2 is refused at the unlock screen. */
  readonly score: 0 | 1 | 2 | 3 | 4;
  readonly bits: number;
  readonly problems: readonly string[];
  readonly acceptable: boolean;
}

export const MIN_PASSPHRASE_LENGTH = 10;

/** Top offenders and their obvious variants. Kept deliberately short. */
const BLOCKLIST = new Set([
  'password',
  'passw0rd',
  'password1',
  'letmein',
  '12345678',
  '123456789',
  '1234567890',
  'qwertyuiop',
  'iloveyou',
  'admin123',
  'welcome1',
  'monkey123',
  'football',
  'baseball',
  'dragon123',
  'sunshine',
  'princess',
  'trustno1',
  'starwars',
  'whatever',
  'changeme',
  'correcthorse',
  'axisfitness',
]);

function characterPoolSize(value: string): number {
  let pool = 0;
  if (/[a-z]/.test(value)) pool += 26;
  if (/[A-Z]/.test(value)) pool += 26;
  if (/[0-9]/.test(value)) pool += 10;
  if (/[^a-zA-Z0-9]/.test(value)) pool += 33;
  return pool || 1;
}

function hasLongRun(value: string): boolean {
  return /(.)\1{2,}/.test(value);
}

function reverse(value: string): string {
  let out = '';
  for (let i = value.length - 1; i >= 0; i -= 1) out += value.charAt(i);
  return out;
}

function hasSequence(value: string): boolean {
  const lower = value.toLowerCase();
  const runs = ['abcdefghijklmnopqrstuvwxyz', '01234567890', 'qwertyuiop', 'asdfghjkl'];
  for (const run of runs) {
    for (let i = 0; i + 4 <= run.length; i += 1) {
      const slice = run.slice(i, i + 4);
      if (lower.includes(slice) || lower.includes(reverse(slice))) return true;
    }
  }
  return false;
}

export function assessPassphrase(value: string): PassphraseAssessment {
  const problems: string[] = [];
  const trimmed = value.normalize('NFKC');
  const words = trimmed.split(/\s+/).filter(Boolean);

  if (trimmed.length < MIN_PASSPHRASE_LENGTH) {
    problems.push(`Use at least ${MIN_PASSPHRASE_LENGTH} characters.`);
  }
  if (BLOCKLIST.has(trimmed.toLowerCase().replace(/\s+/g, ''))) {
    problems.push('That is one of the most-guessed passphrases in the world.');
  }
  if (hasLongRun(trimmed)) problems.push('Avoid repeating the same character three times.');
  if (hasSequence(trimmed)) problems.push('Avoid keyboard runs like "qwer" or "1234".');
  if (words.length === 1 && trimmed.length < 16 && /^[a-z]+$/i.test(trimmed)) {
    problems.push('A single dictionary word is weak — try four unrelated words.');
  }

  // Structural estimate. Multi-word passphrases are scored per word (a rough
  // 11 bits each, the usual diceware-ish figure) because character-pool maths
  // badly undersells them.
  const charBits = Math.log2(characterPoolSize(trimmed)) * trimmed.length;
  const wordBits = words.length >= 3 ? words.length * 11 : 0;
  const bits = Math.round(Math.max(charBits * (problems.length > 0 ? 0.5 : 1), wordBits));

  let score: PassphraseAssessment['score'];
  if (bits < 28) score = 0;
  else if (bits < 40) score = 1;
  else if (bits < 60) score = 2;
  else if (bits < 90) score = 3;
  else score = 4;

  const acceptable =
    trimmed.length >= MIN_PASSPHRASE_LENGTH &&
    score >= 2 &&
    !BLOCKLIST.has(trimmed.toLowerCase().replace(/\s+/g, ''));

  return { score, bits, problems, acceptable };
}

export const SCORE_LABEL: Record<PassphraseAssessment['score'], string> = {
  0: 'Unusable',
  1: 'Weak',
  2: 'Fair',
  3: 'Strong',
  4: 'Very strong',
};
