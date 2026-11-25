// The follow camera's formulas of Navigation: pure arithmetic, no map and no ArkUI.

export const ZOOM_CLOSE: number = 18.5;
export const ZOOM_FAR: number = 15.8;
export const SPEED_MAX_MPS: number = 30;
export const FULL_TILT: number = 55;
/** The tilt is full at this zoom and closer, flat at TILT_FLAT_ZOOM and farther. */
export const TILT_FULL_ZOOM: number = 15;
export const TILT_FLAT_ZOOM: number = 12.5;
/** The car sits this far down the map. */
export const CAR_FRACTION: number = 0.725;
/** The tilt eases in over this long on start. */
export const TILT_RAMP_MS: number = 3000;

/** 18.5 at a stop, 15.8 at 30 m/s and more; v below 0 counts as 0. */
export function followZoom(speedMps: number): number {
  const v = Math.max(0, Math.min(SPEED_MAX_MPS, speedMps));
  return ZOOM_CLOSE - (v / SPEED_MAX_MPS) * (ZOOM_CLOSE - ZOOM_FAR);
}

/** 55° heading-up and 0° north-up, capped by zoom: full at 15 and closer, flat at 12.5 and farther, linear between. */
export function followTilt(headingUp: boolean, zoom: number): number {
  if (!headingUp) {
    return 0;
  }
  if (zoom >= TILT_FULL_ZOOM) {
    return FULL_TILT;
  }
  if (zoom <= TILT_FLAT_ZOOM) {
    return 0;
  }
  return FULL_TILT * (zoom - TILT_FLAT_ZOOM) / (TILT_FULL_ZOOM - TILT_FLAT_ZOOM);
}

/** Degrees into [0, 360). */
export function normalizeDeg(a: number): number {
  const r = a % 360;
  return r < 0 ? r + 360 : r;
}

/** The signed shortest turn from `from` to `to`, in (-180, 180]. */
export function shortestTurn(from: number, to: number): number {
  let d = normalizeDeg(to - from);
  if (d > 180) {
    d -= 360;
  }
  return d;
}

/** The bearing moved the fraction k of the shortest way from current to target. */
export function easeBearing(current: number, target: number, k: number): number {
  return normalizeDeg(current + shortestTurn(current, target) * k);
}

/** The top padding that puts the view's center, and so the car, at CAR_FRACTION of the map's height. */
export function carTopPadding(mapHeight: number): number {
  return Math.max(0, mapHeight * (2 * CAR_FRACTION - 1));
}

/** The arrow's rotation on the screen: the heading seen from a camera turned to `bearing`. */
export function arrowRotation(headingDeg: number, bearingDeg: number): number {
  return normalizeDeg(headingDeg - bearingDeg);
}

/** 0 at the start of the ease-in, 1 after TILT_RAMP_MS. */
export function tiltRamp(elapsedMs: number): number {
  return Math.max(0, Math.min(1, elapsedMs / TILT_RAMP_MS));
}
