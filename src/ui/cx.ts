import type { ModuleId } from '../domain/types';

/**
 * Joins class names, dropping anything falsy.
 *
 * CSS-module lookups are typed `string | undefined` under
 * noUncheckedIndexedAccess, so building class strings by template literal both
 * lies about the type and can silently produce "undefined" in the DOM. This
 * makes the filtering explicit.
 */
export function cx(...parts: (string | false | null | undefined)[]): string {
  return parts.filter(Boolean).join(' ');
}

/** The theme class that remaps --accent* to a module's colour. */
export function moduleClass(module: ModuleId): string {
  return module === 'body' ? 'moduleBody' : 'moduleFace';
}
