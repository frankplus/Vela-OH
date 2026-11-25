// Plain logic of the map engine, apart from the components so that tests can reach it.

/** An angle in degrees, wrapped to [-180, 180). */
export function wrapDegrees(degrees: number): number {
  return (((degrees + 180) % 360) + 360) % 360 - 180;
}

/** The bearing change a rotation gesture applies: the content turns with the fingers, so the bearing goes the other way; none when rotation is off. */
export function rotationTurn(enabled: boolean, angle: number, lastAngle: number): number {
  return enabled ? -wrapDegrees(angle - lastAngle) : 0;
}

/** Degrees of pitch per vp of a two-finger vertical drag, and the pitch range. */
export const TILT_DEGREES_PER_VP = 0.3;
export const MAX_PITCH = 60;
/** How far, vp, the fingers move before the gesture is classified. */
export const CLASSIFY_MIN_MOVE = 8;

/** Two touch points, vp. */
export interface TwoFinger {
  x1: number;
  y1: number;
  x2: number;
  y2: number;
}

/** What a two-finger move is: 'pending' until the fingers moved enough, then 'tilt' or 'other' (pinch, turn, pan). */
export type TwoFingerKind = 'pending' | 'tilt' | 'other';

function spreadOf(f: TwoFinger): number {
  return Math.hypot(f.x2 - f.x1, f.y2 - f.y1);
}

function angleOf(f: TwoFinger): number {
  return Math.atan2(f.y2 - f.y1, f.x2 - f.x1) * 180 / Math.PI;
}

/**
 * Classifies the move of two fingers from where they went down to where they are: a tilt when both move
 * the same way vertically, more than their spread changes and more than their angle turns (as arc length).
 */
export function classifyTwoFinger(start: TwoFinger, cur: TwoFinger): TwoFingerKind {
  const dy1 = cur.y1 - start.y1;
  const dy2 = cur.y2 - start.y2;
  const dyMean = (dy1 + dy2) / 2;
  const spread = Math.abs(spreadOf(cur) - spreadOf(start));
  const arc = Math.abs(wrapDegrees(angleOf(cur) - angleOf(start))) * Math.PI / 180 * spreadOf(start) / 2;
  const vertical = Math.abs(dyMean);
  if (Math.max(vertical, spread, arc) < CLASSIFY_MIN_MOVE) {
    return 'pending';
  }
  const sameWay = dy1 * dy2 > 0;
  if (sameWay && vertical >= CLASSIFY_MIN_MOVE && vertical > spread && vertical > arc) {
    return 'tilt';
  }
  return 'other';
}

/** The pitch after a vertical move of `dyVp` (negative is up) from `pitch`, clamped to 0..60. */
export function tiltedPitch(pitch: number, dyVp: number): number {
  return Math.max(0, Math.min(MAX_PITCH, pitch - dyVp * TILT_DEGREES_PER_VP));
}

/** The pitch change to apply for that move: the clamped pitch minus the current one. */
export function tiltDelta(pitch: number, dyVp: number): number {
  return tiltedPitch(pitch, dyVp) - pitch;
}

export interface LatLngPoint {
  lat: number;
  lng: number;
}

const EARTH_RADIUS_M = 6371008.8;

/** Great-circle distance in meters. */
export function distanceMeters(a: LatLngPoint, b: LatLngPoint): number {
  const p1 = a.lat * Math.PI / 180;
  const p2 = b.lat * Math.PI / 180;
  const dp = p2 - p1;
  const dl = (b.lng - a.lng) * Math.PI / 180;
  const h = Math.sin(dp / 2) * Math.sin(dp / 2) + Math.cos(p1) * Math.cos(p2) * Math.sin(dl / 2) * Math.sin(dl / 2);
  return 2 * EARTH_RADIUS_M * Math.asin(Math.min(1, Math.sqrt(h)));
}

export class SplitLine {
  /** The part up to the distance (empty when the distance is 0). */
  done: LatLngPoint[] = [];
  /** The part from the distance on, starting at the split point (empty at the end). */
  ahead: LatLngPoint[] = [];
}

/** Splits a line at a distance along it; both parts share the split point. */
export function splitPolyline(points: LatLngPoint[], distanceM: number): SplitLine {
  const out = new SplitLine();
  if (points.length === 0) {
    return out;
  }
  if (distanceM <= 0) {
    out.ahead = points.slice();
    return out;
  }
  let acc = 0;
  for (let i = 0; i + 1 < points.length; i++) {
    const seg = distanceMeters(points[i], points[i + 1]);
    if (acc + seg >= distanceM) {
      const t = seg > 0 ? (distanceM - acc) / seg : 1;
      const p: LatLngPoint = {
        lat: points[i].lat + (points[i + 1].lat - points[i].lat) * t,
        lng: points[i].lng + (points[i + 1].lng - points[i].lng) * t,
      };
      out.done = points.slice(0, i + 1);
      out.done.push(p);
      out.ahead = [p];
      for (let j = t < 1 ? i + 1 : i + 2; j < points.length; j++) {
        out.ahead.push(points[j]);
      }
      return out;
    }
    acc += seg;
  }
  out.done = points.slice();
  return out;
}

/**
 * Tells a camera move caused by the user's gesture from one asked for by code: the first
 * gesture event after the camera was at rest is reported once; the next idle clears it.
 */
export class UserMoveTracker {
  private moving = false;

  /** Returns true when this event starts a user move (the listeners are told then). */
  mark(): boolean {
    if (this.moving) {
      return false;
    }
    this.moving = true;
    return true;
  }

  /** The camera came to rest; returns whether the move that ended was the user's. */
  idle(): boolean {
    const was = this.moving;
    this.moving = false;
    return was;
  }

  get byUser(): boolean {
    return this.moving;
  }
}
