/**
 * Date handling, in local time throughout.
 *
 * A "day" is the user's calendar day, not a UTC day: someone scanning at 23:40
 * and again at 00:10 has logged two days, and someone in UTC-7 scanning at
 * 18:00 has not logged tomorrow. Every comparison in the app goes through
 * `dayKey`, so that rule holds in one place.
 */

export type DayKey = string; // YYYY-MM-DD, local

export function dayKey(date: Date | number): DayKey {
  const d = typeof date === 'number' ? new Date(date) : date;
  const year = d.getFullYear();
  const month = `${d.getMonth() + 1}`.padStart(2, '0');
  const day = `${d.getDate()}`.padStart(2, '0');
  return `${year}-${month}-${day}`;
}

export function startOfDay(date: Date | number): Date {
  const d = new Date(typeof date === 'number' ? date : date.getTime());
  d.setHours(0, 0, 0, 0);
  return d;
}

export function addDays(date: Date | number, days: number): Date {
  const d = new Date(typeof date === 'number' ? date : date.getTime());
  d.setDate(d.getDate() + days);
  return d;
}

/** Whole calendar days between two instants, positive when `b` is later. */
export function daysBetween(a: Date | number, b: Date | number): number {
  const from = startOfDay(a).getTime();
  const to = startOfDay(b).getTime();
  return Math.round((to - from) / 86_400_000);
}

const MONTHS = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const WEEKDAYS = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

/** "28 Aug" — the axis labels and timeline captions. */
export function formatShortDate(date: Date | number): string {
  const d = typeof date === 'number' ? new Date(date) : date;
  return `${d.getDate()} ${MONTHS[d.getMonth()] ?? ''}`;
}

/** "FRI 28 AUG" — the Today header overline. */
export function formatHeaderDate(date: Date | number): string {
  const d = typeof date === 'number' ? new Date(date) : date;
  return `${WEEKDAYS[d.getDay()] ?? ''} ${d.getDate()} ${MONTHS[d.getMonth()] ?? ''}`.toUpperCase();
}

/** "21:07" — 24-hour, zero-padded, as the readout overline shows it. */
export function formatClock(date: Date | number): string {
  const d = typeof date === 'number' ? new Date(date) : date;
  return `${`${d.getHours()}`.padStart(2, '0')}:${`${d.getMinutes()}`.padStart(2, '0')}`;
}

/** Parses "07:00" into minutes since midnight; undefined when malformed. */
export function parseClock(value: string): number | undefined {
  const match = /^([01]\d|2[0-3]):([0-5]\d)$/u.exec(value);
  if (!match) return undefined;
  return Number(match[1]) * 60 + Number(match[2]);
}

export function isWithinWindow(now: Date, start: string, end: string): boolean {
  const minutes = now.getHours() * 60 + now.getMinutes();
  const from = parseClock(start);
  const to = parseClock(end);
  if (from === undefined || to === undefined) return true;
  return from <= to ? minutes >= from && minutes <= to : minutes >= from || minutes <= to;
}
