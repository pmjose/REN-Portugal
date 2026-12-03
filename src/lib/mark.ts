// The REN mark is two triangles meeting at a point: lime on the left, sky blue on the right (official colours,
// public/brand/ren-mark.svg). On the gate it is built from particles, so both the particle engine and the reveal
// overlay place it with this one geometry. Units are CSS pixels.

export const LIME = '#B7D43D';
export const SKY = '#63C5F0';

export type MarkGeometry = { cx: number; cy: number; half: number };

/** Where the mark forms: centred, slightly above the middle (where the teaser headline sat). */
export function markGeometry(w: number, h: number): MarkGeometry {
  const half = Math.max(54, Math.min(150, Math.min(w, h) * 0.15));
  return { cx: w / 2, cy: h * 0.46, half };
}

/**
 * Uniform random point inside one triangle of the unit mark, in [-1, 1] units.
 * Group 0 is the left triangle (-1,-1) (-1,1) (0,0); group 1 is its mirror image.
 */
export function samplePoint(group: 0 | 1): [number, number] {
  let r1 = Math.random();
  let r2 = Math.random();
  if (r1 + r2 > 1) { r1 = 1 - r1; r2 = 1 - r2; }
  const x = -1 + r2;
  const y = -1 + 2 * r1 + r2;
  return group === 0 ? [x, y] : [-x, y];
}
