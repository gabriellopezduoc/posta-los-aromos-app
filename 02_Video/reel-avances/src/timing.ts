export const FPS = 30;

export const SCENE_FRAMES = {
  intro: 360, // 12 s
  contexto: 540, // 18 s
  baseDatos: 840, // 28 s
  reglas: 510, // 17 s
  api: 690, // 23 s
  flujo: 600, // 20 s
  calidad: 420, // 14 s
  futuro: 780, // 26 s
  cierre: 780, // 26 s
} as const;

export const TRANSITION_FRAMES = 15;

export const TOTAL_FRAMES =
  Object.values(SCENE_FRAMES).reduce((a, b) => a + b, 0) - 8 * TRANSITION_FRAMES; // 5400 = 180 s
