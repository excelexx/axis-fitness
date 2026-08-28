/**
 * The handful of design tokens that JavaScript needs (chart fills, canvas
 * drawing, the colour a delta is painted in). CSS remains the source of truth
 * for everything else; `tokens.test.ts` parses tokens.css and fails if any
 * value here drifts from it.
 */
export const color = {
  bg: '#ffffff',
  ink: '#1c1c1e',
  surface: '#f2f2f7',
  hairline: '#ececf1',
  textMuted: '#8e8e96',
  textMuted2: '#6e6e76',
  textFaint: '#a6a6ae',
  tabInactive: '#c4c4cc',
  body: '#ff5a3d',
  bodyTint: '#ffe7e1',
  bodyDeep: '#c4402a',
  bodyLight: '#ff8c74',
  face: '#2d5bff',
  faceTint: '#e4eaff',
  faceMid: '#6b7cb8',
  facePale: '#c8d5ff',
  faceMidBar: '#7e9bff',
  warn: '#ffd84c',
  cameraBg: '#1c1c1e',
  cameraChip: '#2a2a2e',
} as const;

/** CSS custom-property name for each token above, used by the drift test. */
export const cssVarName: Record<keyof typeof color, string> = {
  bg: '--bg',
  ink: '--ink',
  surface: '--surface',
  hairline: '--hairline',
  textMuted: '--text-muted',
  textMuted2: '--text-muted-2',
  textFaint: '--text-faint',
  tabInactive: '--tab-inactive',
  body: '--body',
  bodyTint: '--body-tint',
  bodyDeep: '--body-deep',
  bodyLight: '--body-light',
  face: '--face',
  faceTint: '--face-tint',
  faceMid: '--face-mid',
  facePale: '--face-pale',
  faceMidBar: '--face-mid-bar',
  warn: '--warn',
  cameraBg: '--camera-bg',
  cameraChip: '--camera-chip',
};

export const device = { width: 390, height: 844 } as const;
